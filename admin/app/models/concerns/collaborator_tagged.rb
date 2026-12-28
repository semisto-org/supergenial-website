# Sales and purchase documents can be tagged with the collaborator they are about.
module CollaboratorTagged
  extend ActiveSupport::Concern

  included do
    belongs_to :collaborator, class_name: "User", optional: true
    validate :collaborator_has_the_role, if: -> { will_save_change_to_collaborator_id? && collaborator }
  end

  private
    def collaborator_has_the_role
      errors.add(:collaborator_id, "n'est pas un compte collaborateur") unless collaborator.collaborator?
    end
end
