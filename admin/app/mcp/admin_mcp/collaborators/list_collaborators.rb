class AdminMcp::Collaborators::ListCollaborators < AdminMcp::Tool
  description "List collaborators (people whose work Super Génial invoices and whose expenses it bears) with their revenue, " \
              "expenses and balance, excluding VAT, from the documents tagged with their name."
  read_only!
  input_schema(properties: { year: { type: "integer", description: "Defaults to the current year." } })

  class << self
    private
      def perform(year: Date.current.year)
        accounts = User.collaborator.order(:name).map { |collaborator| CollaboratorAccount.new(collaborator, year:) }
        { year:, collaborators: accounts.map { |account| AdminMcp::Serializer.collaborator_account(account) } }
      end
  end
end
