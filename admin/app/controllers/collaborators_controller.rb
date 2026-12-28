# The dashboard of each collaborator: revenue and expenses tagged with their name.
# A collaborator only opens their own; the other roles open all of them.
class CollaboratorsController < ApplicationController
  allow_collaborators only: :show

  def index
    @accounts = User.collaborator.order(:name, :email_address).map { |collaborator| CollaboratorAccount.new(collaborator) }
  end

  def show
    collaborator = User.collaborator.find_by(id: params[:id])
    return confine_collaborators if Current.user.collaborator? && collaborator != Current.user
    raise ActiveRecord::RecordNotFound unless collaborator

    @account = CollaboratorAccount.new(collaborator, year: (params[:year].presence || Date.current.year).to_i)
  end
end
