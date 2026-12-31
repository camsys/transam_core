require 'rails_helper'

# TTPLAT-3132: AssetsController#index, #new and #create have no @asset when
# authorize_resource runs (get_asset only runs for member actions), so
# cancancan authorizes them against a class. With no :class option it derives
# that class from the controller name, which gives the legacy Asset. Once the
# Asset rules were removed, every non-admin was sent to /401 on
# GET /inventory/new and POST /inventory; once Asset itself is deleted
# (TTPLAT-3067), the lookup raises NameError for every role. The controller
# now names the survivor class, asset_base_class_name.
#
# Core's own Ability grants :manage, :all to every role, so these examples
# stub current_ability with the role class the apps build: Abilities::Authorized
# for a normal user, Abilities::Guest for a guest. The stub builds the ability
# on its first call, inside the request, and keeps it for the request as
# current_ability does, so with Asset hidden it is built without Asset too.
#
# new and create are called without an asset type, so their action bodies
# redirect to the root page ("Asset class ... not found"). Reaching that
# redirect shows authorization passed; these examples assert on the redirect
# only and do not stub the action.
#
# Hiding Asset: hide_const alone is not enough in the dummy app. The classic
# autoloader still finds app/models/asset.rb and raises LoadError. Blocking the
# file lookup as well gives the NameError that production raises once asset.rb
# is gone.
#
# Association reflections memoize their class (@klass), and compute_type
# looks classes up through ActiveSupport's class cache. Once an earlier
# example in the same process has resolved an association to Asset, hiding
# the constant no longer reaches either cache, so the hidden context forgets
# any memoized Asset class and clears the class cache (as a Rails reload
# does). A fresh process with no Asset behaves this way.
#
# hide_legacy_asset and forget_memoized_asset_class are copied from
# spec/controllers/dashboards_controller_spec.rb.
RSpec.describe AssetsController, :type => :controller do

  def hide_legacy_asset
    forget_memoized_asset_class
    hide_const('Asset')
    allow(ActiveSupport::Dependencies).to receive(:search_for_file).and_wrap_original do |m, path_suffix|
      path_suffix == 'asset' ? nil : m.call(path_suffix)
    end
  end

  def forget_memoized_asset_class
    ActiveRecord::Base.descendants.each do |model|
      model.reflect_on_all_associations.each do |reflection|
        candidates = [reflection]
        candidates << reflection.send(:delegate_reflection) if reflection.respond_to?(:delegate_reflection, true)
        candidates.each do |r|
          next unless r.instance_variable_defined?(:@klass)
          r.instance_variable_set(:@klass, nil) if r.instance_variable_get(:@klass).try(:name) == 'Asset'
        end
      end
    end
    ActiveSupport::Dependencies::Reference.clear!
  end

  # Created before Asset is hidden, so only the controller and the ability run without it.
  # The user can edit in its own organization and can view the other one, so
  # get_asset finds an asset in either and authorization decides.
  let!(:other_org) { create(:organization) }
  let!(:user) do
    u = create(:normal_user)
    u.organizations << u.organization
    u.viewable_organizations << u.organization
    u.viewable_organizations << other_org
    u
  end
  let!(:guest) { create(:guest) }

  # Abilities::Authorized and Abilities::Guest merge their module abilities
  # (AuthorizedCoreAbility and so on) from this list.
  before(:each) do
    allow(SystemConfig).to receive(:transam_module_names).and_return(['core'])
  end

  context 'as a normal user (Abilities::Authorized)' do
    before(:each) do
      sign_in user
      ability = nil
      allow(controller).to receive(:current_ability) { ability ||= Abilities::Authorized.new(user) }
    end

    shared_examples 'class-level actions are not refused' do
      it 'GET new is not refused' do
        get :new

        expect(response).not_to redirect_to('/401')
        expect(response).to redirect_to(root_path)
      end

      it 'POST create is not refused' do
        post :create, params: { asset: { asset_subtype_id: '0' } }

        expect(response).not_to redirect_to('/401')
        expect(response).to redirect_to(root_path)
      end

      it 'GET index is not refused' do
        get :index

        expect(response).not_to redirect_to('/401')
        expect(response).to have_http_status(:ok)
      end
    end

    context 'with Asset present' do
      it_behaves_like 'class-level actions are not refused'

      # Member actions authorize @asset, which get_asset loads first, so the
      # instance rule decides rather than the class.
      it 'GET edit on an asset in another organization is refused' do
        other_asset = create(:transam_asset, organization: other_org)

        get :edit, params: { id: other_asset.object_key }

        expect(response).to redirect_to('/401')
      end

      it 'GET edit on an asset in its own organization is not refused' do
        own_asset = create(:transam_asset, organization: user.organization)

        get :edit, params: { id: own_asset.object_key }

        expect(response).not_to redirect_to('/401')
        expect(response).to have_http_status(:ok)
      end
    end

    context 'with Asset hidden' do
      before(:each) { hide_legacy_asset }

      it_behaves_like 'class-level actions are not refused'
    end
  end

  context 'as a guest (Abilities::Guest)' do
    before(:each) do
      sign_in guest
      ability = nil
      allow(controller).to receive(:current_ability) { ability ||= Abilities::Guest.new(guest) }
    end

    it 'GET new is refused' do
      get :new

      expect(response).to redirect_to('/401')
    end

    it 'POST create is refused' do
      post :create, params: { asset: { asset_subtype_id: '0' } }

      expect(response).to redirect_to('/401')
    end
  end
end
