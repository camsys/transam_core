module Abilities
  class AuthorizedUploadAbility
    include CanCan::Ability

    def initialize(user, organization_ids=[])

      if organization_ids.empty?
        organization_ids = user.organization_ids
      end

      #-------------------------------------------------------------------------
      # Uploads
      #-------------------------------------------------------------------------
      can :create,  [Upload]

      # can update and remove uploads as long as they are not being processed
      # TTPLAT-3132: no longer checks multi-org spreadsheets through the assets linked to an upload. That lookup read the legacy assets table, frozen since 2019; see the decision on TTPLAT-3132 (2026-12-08).
      can [:update, :destroy], Upload do |u|
        (organization_ids.include? u.organization_id) && ([1,3,4,5].include? u.file_status_type_id)
      end

      can :read, FileContentType

    end
  end
end