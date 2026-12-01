class AdminMcp::Invoices::DuplicateInvoice < AdminMcp::Tool
  description "Create a new draft invoice copying an invoice made in the admin (same client, project, label, VAT settings " \
              "and lines; the number and dates are assigned when it is issued). Adjust it with save_invoice, then issue it with issue_invoice."
  writes!
  input_schema(properties: { invoice_id: { type: "integer" } }, required: [ "invoice_id" ])

  class << self
    private
      def perform(invoice_id:)
        invoice = find(Invoice, invoice_id)
        raise ArgumentError, "Only an invoice made in the admin can be duplicated (not a credit note nor an imported document)." unless invoice.duplicable?
        duplicate = invoice.build_duplicate
        duplicate.save!
        { invoice: AdminMcp::Serializer.invoice(duplicate, detail: true) }
      end
  end
end
