class AdminMcp::PurchaseInvoices::ListPurchaseInvoices < AdminMcp::Tool
  description "List purchase invoices and credit notes received from suppliers, most recent first. Amounts are in euros; " \
              "those of credit notes are negative."
  read_only!
  input_schema(properties: {
    query: { type: "string", description: "Part of the supplier name or of the document number." },
    year: { type: "integer" },
    status: { type: "string", enum: PurchaseInvoice::STATUSES.keys },
    unpaid_only: { type: "boolean", description: "Documents without a payment date." },
    limit: { type: "integer", minimum: 1, maximum: 500, description: "Defaults to 100." }
  })

  class << self
    private
      def perform(query: nil, year: nil, status: nil, unpaid_only: false, limit: 100)
        purchases = PurchaseInvoice.recent.includes(:supplier).left_joins(:supplier)
        if query.present?
          pattern = "%#{PurchaseInvoice.sanitize_sql_like(query)}%"
          purchases = purchases.where("suppliers.name LIKE :pattern ESCAPE '\\' OR seller_name LIKE :pattern ESCAPE '\\' OR number LIKE :pattern ESCAPE '\\'", pattern:)
        end
        purchases = purchases.where(status:) if status
        purchases = purchases.issued_between(Date.new(year).all_year) if year
        purchases = purchases.where(paid_on: nil) if unpaid_only
        { purchase_invoices: purchases.limit(limit).map { |purchase| AdminMcp::Serializer.purchase_invoice(purchase) },
          total_count: purchases.count }
      end
  end
end
