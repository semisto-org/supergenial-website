class AdminMcp::BankTransactions::MatchBankTransactions < AdminMcp::Tool
  description "Reconcile bank movements with the document each one pays; the document is marked as paid on the booking date " \
              "unless it already has a payment date. All or nothing: one refused match cancels the whole call. A match is refused when the " \
              "movement is not to reconcile, when the document is a draft or is linked to another movement, or when the amounts differ. " \
              "When several documents could fit, ask the user. Undo with unmatch_bank_transaction."
  writes!
  input_schema(properties: {
    matches: {
      type: "array", minItems: 1, maxItems: 100,
      items: {
        type: "object",
        properties: {
          bank_transaction_id: { type: "integer" },
          document_type: { type: "string", enum: %w[ invoice purchase_invoice ] },
          document_id: { type: "integer" },
          allow_amount_difference: { type: "boolean", description: "Accept different amounts, only when the user confirmed it. Defaults to false." }
        },
        required: %w[ bank_transaction_id document_type document_id ]
      }
    }
  }, required: [ "matches" ])

  class << self
    private
      def perform(matches:)
        matched = BankTransaction.transaction { matches.map { |match| reconcile(**match.to_h.symbolize_keys) } }
        { bank_transactions: matched.map { |transaction| AdminMcp::Serializer.bank_transaction(transaction) } }
      end

      def reconcile(bank_transaction_id:, document_type:, document_id:, allow_amount_difference: false)
        transaction = find(BankTransaction, bank_transaction_id)
        refuse(transaction, "it is already #{transaction.status}") unless transaction.unmatched?

        document = find(document_type == "invoice" ? Invoice : PurchaseInvoice, document_id)
        refuse(transaction, "invoice #{document_id} is a draft") if document.is_a?(Invoice) && document.draft?
        other = BankTransaction.find_by(document_type => document)
        refuse(transaction, "#{document_type} #{document_id} is already linked to movement #{other.id}") if other

        expected = transaction.expected_amount(document)
        if expected != transaction.amount && !allow_amount_difference
          refuse(transaction, "its amount is #{transaction.amount.to_f}, #{document_type} #{document_id} expects #{expected.to_f}")
        end
        transaction.match!(document)
        transaction
      end

      def refuse(transaction, reason) = raise(ArgumentError, "Bank transaction #{transaction.id} not matched, nothing was changed: #{reason}.")
  end
end
