require 'rails_helper'

# TTPLAT-3113: remove_policy_rule asks the rule whether surviving assets use it
# (PolicyAssetSubtypeRule#used_by_assets?), instead of counting the legacy assets
# table inline.
RSpec.describe PoliciesController, :type => :controller do

  let(:test_user) { create(:admin) }
  let(:organization) { test_user.organization }
  let(:policy) { create(:policy, :organization => organization) }
  let(:rule) { create(:policy_asset_subtype_rule, :policy => policy) }

  # remove_policy_rule calls notify_user_immediately, which only bpt's
  # ApplicationController defines; core's dummy has no such method. Stand in for it
  # on this controller instance and record the messages, so the examples can tell
  # which branch ran. (allow() is refused: verify_partial_doubles is on.)
  let(:notices) { [] }

  before(:each) do
    test_user.viewable_organizations << organization
    sign_in test_user
    recorded = notices
    controller.define_singleton_method(:notify_user_immediately) { |message, *_rest| recorded << message }
  end

  describe 'DELETE remove_policy_rule' do
    # Both examples first check the action itself ran: get_policy redirects when the
    # policy is outside the user's filter, and a redirect would leave the rule in place.

    it 'keeps a rule whose subtype a surviving asset in the organization uses' do
      create(:transam_asset, :organization => organization, :asset_subtype => rule.asset_subtype)

      delete :remove_policy_rule, params: {id: policy.object_key, rule: rule.id}, format: :js

      expect(response).to have_http_status(:ok)
      expect(assigns(:policy)).to eq(policy)
      expect(notices).to eq(["Can't remove a default rule being used from #{policy}"])
      expect(PolicyAssetSubtypeRule.find_by(id: rule.id)).to be_present
    end

    it 'removes a rule no asset in the organization uses' do
      delete :remove_policy_rule, params: {id: policy.object_key, rule: rule.id}, format: :js

      expect(response).to have_http_status(:ok)
      expect(assigns(:policy)).to eq(policy)
      expect(notices).to eq(["Rule was successfully removed from #{policy}"])
      expect(PolicyAssetSubtypeRule.find_by(id: rule.id)).to be_nil
    end
  end
end
