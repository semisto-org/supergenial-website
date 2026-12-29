class AdminMcp::Collaborators::TagDocuments < AdminMcp::Tool
  description "Tag invoices and purchase invoices with the collaborator they are about (see list_collaborators), so that they " \
              "count in their dashboard. Works on issued and booked documents. A null collaborator_id removes the tag. " \
              "All documents are tagged, or none if one fails."
  writes!(idempotent: true)
  input_schema(properties: {
    collaborator_id: { type: [ "integer", "null" ] },
    invoice_ids: { type: "array", items: { type: "integer" } },
    purchase_invoice_ids: { type: "array", items: { type: "integer" } }
  }, required: %w[ collaborator_id ])

  class << self
    private
      def perform(collaborator_id:, invoice_ids: [], purchase_invoice_ids: [])
        raise ArgumentError, "Give at least one invoice_ids or purchase_invoice_ids" if invoice_ids.empty? && purchase_invoice_ids.empty?

        collaborator = find(User.collaborator, collaborator_id) if collaborator_id
        documents = find(Invoice, invoice_ids) + find(PurchaseInvoice, purchase_invoice_ids)
        ApplicationRecord.transaction { documents.each { |document| document.update!(collaborator:) } }
        { collaborator: collaborator&.display_name, tagged_invoices: invoice_ids.uniq.size, tagged_purchase_invoices: purchase_invoice_ids.uniq.size }
      end
  end
end
