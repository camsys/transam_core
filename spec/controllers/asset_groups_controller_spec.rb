require 'rails_helper'

RSpec.describe AssetGroupsController, :type => :controller do

  let(:test_group) { create(:asset_group) }

  before(:each) do
    sign_in create(:admin, :organization => test_group.organization)
  end

  it 'GET index' do
    get :index

    expect(assigns(:organization)).to eq(Organization.get_typed_organization(test_group.organization))
    expect(assigns(:asset_groups)).to include(test_group)
  end
  it 'GET show' do
    create(:buslike_asset, :asset_groups => [test_group])
    get :show, params: {id: test_group.object_key}

    expect(assigns(:asset_group)).to eq(test_group)
    expect(assigns(:total_assets)).to eq(1)
  end

  it 'GET new' do
    get :new

    expect(assigns(:asset_group).to_json).to eq(AssetGroup.new.to_json)
  end
  it 'GET edit' do
    get :edit, params: {id: test_group.object_key}

    expect(assigns(:asset_group)).to eq(test_group)
  end

  it 'POST create' do
    post :create, params: {asset_group: attributes_for(:asset_group, :description => 'new asset group test')}

    expect(assigns(:asset_group).description).to eq('new asset group test')
    expect(assigns(:asset_group).active).to be true
    expect(assigns(:asset_group).organization).to eq(Organization.get_typed_organization(subject.current_user.organization))
  end
  it 'PUT update' do
    put :update, params: {id: test_group.object_key, asset_group: {:description => 'new description'}}
    test_group.reload

    expect(assigns(:asset_group)).to eq(test_group)
    expect(test_group.description).to eq('new description')
  end

  it 'DELETE destroy' do
    delete :destroy, params: {id: test_group.object_key}

    expect(AssetGroup.find_by(:object_key => test_group.object_key)).to be nil
  end

  # TTPLAT-3132: creating a group from the cached inventory list looks the
  # assets up through TransamAsset, not the legacy Asset class, and adds the
  # TransamAsset records themselves. The cache is written the way
  # TransamController#cache_objects writes it: a list of object keys under the
  # signed-in user's key.
  #
  # Hiding Asset: hide_const alone is not enough in the dummy app. The classic
  # autoloader still finds app/models/asset.rb and raises LoadError. Blocking
  # the file lookup as well gives the NameError that production raises once
  # asset.rb is gone.
  describe 'POST create from the cached asset list' do

    def hide_legacy_asset
      hide_const('Asset')
      allow(ActiveSupport::Dependencies).to receive(:search_for_file).and_wrap_original do |m, path_suffix|
        path_suffix == 'asset' ? nil : m.call(path_suffix)
      end
    end

    # Created before Asset is hidden, so only the controller runs without it.
    let!(:cached_assets) { create_list(:buslike_asset, 2, :organization => test_group.organization) }

    before do
      cache_key = "%06d:%s" % [subject.current_user.id, AssetsController::INDEX_KEY_LIST_VAR]
      Rails.cache.write(cache_key, cached_assets.map(&:object_key))
    end

    shared_examples 'group from cached survivors' do
      it 'adds both cached survivor assets to the new group' do
        post :create, params: {use_cached_assets: '1', asset_group: attributes_for(:asset_group, :description => 'cached group test')}

        expect(assigns(:asset_group).assets).to match_array(cached_assets)
      end
    end

    context 'with Asset present' do
      it_behaves_like 'group from cached survivors'
    end

    context 'with Asset hidden' do
      before { hide_legacy_asset }
      it_behaves_like 'group from cached survivors'
    end
  end

end
