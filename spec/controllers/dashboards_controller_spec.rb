require 'rails_helper'

RSpec.describe DashboardsController, :type => :controller do

  before(:each) do
    sign_in create(:admin)
  end

  it 'GET index' do
    get :index

    expect(assigns(:organization)).not_to be nil
  end

  # TTPLAT-3132: the home page used to build a "Tagged Assets" queue from
  # current_user.assets, which went through the asset tag join model to the
  # legacy Asset class. The queue, the User#assets association and that join
  # model are gone, so the page renders for every role with an empty queue
  # list, with or without Asset.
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
  describe 'GET index without the tagged assets queue' do
    render_views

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

    [:admin, :manager, :normal_user].each do |role|
      context "as #{role}" do
        # Created before Asset is hidden, so only the controller and views run without it.
        let!(:user) { create(role) }

        # Replaces the admin signed in by the outer before.
        before(:each) { sign_in user }

        context 'with Asset present' do
          it 'renders with no queues' do
            get :index

            expect(response).to have_http_status(:ok)
            expect(assigns(:queues)).to eq([])
          end
        end

        context 'with Asset hidden' do
          before(:each) { hide_legacy_asset }

          it 'renders with no queues' do
            get :index

            expect(response).to have_http_status(:ok)
            expect(assigns(:queues)).to eq([])
          end
        end
      end
    end
  end
end
