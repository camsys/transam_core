#-------------------------------------------------------------------------------
#
# PolicyAssetSubtypeRuleAssetUsage
#
# Default answer to "is any asset in these organizations using this rule?",
# by organization and asset subtype only. Core cannot see fuel type.
#
# Engines that know more override used_by_assets? in a module included into
# PolicyAssetSubtypeRule after this one (transam_transit does, from its
# to_prepare initializer). The default lives in this concern, not in the class
# body, because a method defined in the class body would shadow the engine's
# module and the override would never run.
#
#-------------------------------------------------------------------------------
module PolicyAssetSubtypeRuleAssetUsage
  extend ActiveSupport::Concern

  def used_by_assets?(org_ids)
    TransamAsset.where(organization_id: org_ids, asset_subtype_id: self.asset_subtype_id).exists?
  end

end
