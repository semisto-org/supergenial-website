# Collaborators only see their own dashboard. Every controller refuses them by default;
# one opens an action to them with `allow_collaborators`.
module CollaboratorConfinement
  extend ActiveSupport::Concern

  included do
    before_action :confine_collaborators
  end

  class_methods do
    def allow_collaborators(**options)
      skip_before_action :confine_collaborators, **options
    end
  end

  private
    def confine_collaborators
      redirect_to collaborator_path(Current.user), status: :see_other if Current.user&.collaborator?
    end
end
