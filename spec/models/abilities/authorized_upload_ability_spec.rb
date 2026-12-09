require 'rails_helper'

# TTPLAT-3132: the upload rules no longer name Asset. The block of
# `can [:update, :destroy], Upload` used to look up the legacy assets linked to
# an upload; that lookup was dropped (decision on TTPLAT-3132, 2026-12-08).
# The hidden-Asset contexts are now a regression guard for the whole ability:
# every example calls can? on an upload, so the block runs without Asset.
# The cross-org case is deliberately not granted: an upload of another
# organization stays out of reach even when a survivor asset in the user's
# organization points at it.
#
# Hiding Asset: hide_const alone is not enough in the dummy app. The classic
# autoloader still finds app/models/asset.rb and raises LoadError. Blocking the
# file lookup as well gives the NameError that production raises once asset.rb
# is gone.
RSpec.describe Abilities::AuthorizedUploadAbility, :type => :model do

  # Created before Asset is hidden, so only the ability code runs without it.
  let!(:user) do
    u = create(:normal_user)
    u.organizations << u.organization
    u
  end
  let!(:other_org) { create(:organization) }

  # file_status_type_id 1, 3, 4 and 5 allow update and destroy; 2 does not.
  let!(:own_upload)         { create(:upload, organization: user.organization, user: user, file_status_type_id: 1) }
  let!(:own_upload_running) { create(:upload, organization: user.organization, user: user, file_status_type_id: 2) }
  let!(:other_upload)       { create(:upload, organization: other_org, file_status_type_id: 1) }

  def hide_legacy_asset
    hide_const('Asset')
    allow(ActiveSupport::Dependencies).to receive(:search_for_file).and_wrap_original do |m, path_suffix|
      path_suffix == 'asset' ? nil : m.call(path_suffix)
    end
  end

  shared_examples 'survivor upload rights' do
    it 'can update and destroy an upload of its own organization that is not being processed' do
      expect(ability.can?(:update, own_upload)).to be true
      expect(ability.can?(:destroy, own_upload)).to be true
    end

    it 'cannot update an upload of its own organization that is being processed' do
      expect(ability.can?(:update, own_upload)).to be true
      expect(ability.can?(:update, own_upload_running)).to be false
    end

    it 'cannot update an upload of another organization' do
      expect(ability.can?(:update, own_upload)).to be true
      expect(ability.can?(:update, other_upload)).to be false
    end

    it "does not grant an upload of another organization because a survivor asset in the user's organization points at it" do
      linked_asset = create(:buslike_asset, organization: user.organization)
      linked_asset.update_column(:upload_id, other_upload.id)

      expect(ability.can?(:update, own_upload)).to be true
      expect(ability.can?(:update, other_upload)).to be false
      expect(ability.can?(:destroy, other_upload)).to be false
    end
  end

  context 'with Asset present' do
    describe 'the ability itself' do
      subject(:ability) { described_class.new(user) }
      it_behaves_like 'survivor upload rights'
    end

    describe 'merged through Abilities::Authorized' do
      before { allow(SystemConfig).to receive(:transam_module_names).and_return(['core']) }
      subject(:ability) { Abilities::Authorized.new(user) }
      it_behaves_like 'survivor upload rights'
    end
  end

  context 'with Asset hidden' do
    before { hide_legacy_asset }

    describe 'the ability itself' do
      subject(:ability) { described_class.new(user) }
      it_behaves_like 'survivor upload rights'
    end

    describe 'merged through Abilities::Authorized' do
      before { allow(SystemConfig).to receive(:transam_module_names).and_return(['core']) }
      subject(:ability) { Abilities::Authorized.new(user) }
      it_behaves_like 'survivor upload rights'
    end
  end

  describe 'the hidden-Asset harness' do
    it 'makes Asset unresolvable with a NameError, as in production after TTPLAT-3067' do
      hide_legacy_asset
      expect { Object.const_get('Asset') }.to raise_error(NameError, /uninitialized constant Asset/)
    end
  end
end
