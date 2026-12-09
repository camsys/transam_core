require 'rails_helper'

# TTPLAT-3132: the ability must build, with the survivor (TransamAssetRecord)
# rights unchanged, once the legacy Asset model is deleted (TTPLAT-3067).
#
# Abilities::Manager builds its module abilities with `... rescue nil`, so a
# NameError from a legacy `Asset` rule drops the whole module silently. The
# examples below therefore assert the survivor rights both on the leaf ability
# and through the role class. Every example asserts at least one granted
# right, so a dropped module fails it rather than passing the "cannot" checks.
#
# Hiding Asset: hide_const alone is not enough in the dummy app. The classic
# autoloader still finds app/models/asset.rb and raises LoadError, which
# `rescue nil` does not catch. Blocking the file lookup as well gives the
# NameError that production raises once asset.rb is gone.
RSpec.describe Abilities::ManagerAssetAbility, :type => :model do

  # Created before Asset is hidden, so only the ability code runs without it.
  let!(:user) do
    u = create(:manager)
    u.organizations << u.organization
    u
  end
  let!(:other_org) { create(:organization) }

  let(:own_asset)            { TransamAsset.new(organization_id: user.organization_id) }
  let(:own_undisposable)     { TransamAsset.new(organization_id: user.organization_id) }
  let(:other_asset)          { TransamAsset.new(organization_id: other_org.id) }

  before do
    allow(own_asset).to receive(:disposable?).with(true).and_return(true)
    allow(own_undisposable).to receive(:disposable?).with(true).and_return(false)
    allow(other_asset).to receive(:disposable?).with(true).and_return(true)
  end

  def hide_legacy_asset
    hide_const('Asset')
    allow(ActiveSupport::Dependencies).to receive(:search_for_file).and_wrap_original do |m, path_suffix|
      path_suffix == 'asset' ? nil : m.call(path_suffix)
    end
  end

  shared_examples 'survivor asset rights' do
    it 'can dispose a disposable survivor asset it owns' do
      expect(DispositionUpdateEvent.asset_event_type.try(:active)).to be_truthy
      expect(ability.can?(:dispose, own_asset)).to be true
    end

    it 'cannot dispose a survivor asset that is not disposable' do
      expect(ability.can?(:dispose, own_asset)).to be true
      expect(ability.can?(:dispose, own_undisposable)).to be false
    end

    it 'cannot dispose a disposable survivor asset outside its organization list' do
      expect(ability.can?(:dispose, own_asset)).to be true
      expect(ability.can?(:dispose, other_asset)).to be false
    end

    it 'is not granted destroy on a survivor asset' do
      expect(ability.can?(:dispose, own_asset)).to be true
      expect(ability.can?(:destroy, own_asset)).to be false
    end
  end

  context 'with Asset present' do
    describe 'the ability itself' do
      subject(:ability) { described_class.new(user) }
      it_behaves_like 'survivor asset rights'
    end

    describe 'merged through Abilities::Manager' do
      before { allow(SystemConfig).to receive(:transam_module_names).and_return(['core']) }
      subject(:ability) { Abilities::Manager.new(user) }
      it_behaves_like 'survivor asset rights'
    end
  end

  context 'with Asset hidden' do
    before { hide_legacy_asset }

    it 'builds without raising' do
      expect { described_class.new(user) }.not_to raise_error
    end

    describe 'the ability itself' do
      subject(:ability) { described_class.new(user) }
      it_behaves_like 'survivor asset rights'
    end

    describe 'merged through Abilities::Manager' do
      before { allow(SystemConfig).to receive(:transam_module_names).and_return(['core']) }
      subject(:ability) { Abilities::Manager.new(user) }
      it_behaves_like 'survivor asset rights'
    end
  end

  describe 'the hidden-Asset harness' do
    it 'makes Asset unresolvable with a NameError, as in production after TTPLAT-3067' do
      hide_legacy_asset
      expect { Object.const_get('Asset') }.to raise_error(NameError, /uninitialized constant Asset/)
    end
  end
end
