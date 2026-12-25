class AdminMcp::BankTransactions::ListBankTransactions < AdminMcp::Tool
  description "List the movements of the bank account, most recent first. amount is signed: positive for money in, negative " \
              "for money out. with_candidates adds, to each unmatched movement, the unpaid documents closest in amount " \
              "(sales invoices for money in, purchase invoices for money out)."
  read_only!
  input_schema(properties: {
    status: { type: "string", enum: BankTransaction::STATUSES.keys, description: "unmatched: to reconcile; matched: linked to a document; ignored: classified without document." },
    direction: { type: "string", enum: %w[ in out ] },
    from: { type: "string", description: "Booked on or after (YYYY-MM-DD)." },
    to: { type: "string", description: "Booked on or before (YYYY-MM-DD)." },
    with_candidates: { type: "boolean", description: "Defaults to false." },
    limit: { type: "integer", minimum: 1, maximum: 500, description: "Defaults to 100." }
  })

  class << self
    private
      def perform(status: nil, direction: nil, from: nil, to: nil, with_candidates: false, limit: 100)
        transactions = BankTransaction.recent.includes({ invoice: :client }, { purchase_invoice: :supplier })
        transactions = transactions.where(status:) if status
        transactions = transactions.where(direction == "in" ? "amount > 0" : "amount < 0") if direction
        transactions = transactions.where(booked_on: parse_date(from, "from")..parse_date(to, "to")) if from.present? || to.present?
        { bank_transactions: transactions.limit(limit).map { |transaction| AdminMcp::Serializer.bank_transaction(transaction, candidates: with_candidates) },
          total_count: transactions.count,
          counts_by_status: BankTransaction.group(:status).count }
      end
  end
end
