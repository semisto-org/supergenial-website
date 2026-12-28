# The user (role "collaborator") a sales or purchase document is about. No database foreign key: SQLite would
# rebuild both tables to add one; User refuses to be destroyed while documents are tagged.
class TagDocumentsWithACollaborator < ActiveRecord::Migration[8.1]
  def change
    add_reference :invoices, :collaborator, type: :integer
    add_reference :purchase_invoices, :collaborator, type: :integer
  end
end
