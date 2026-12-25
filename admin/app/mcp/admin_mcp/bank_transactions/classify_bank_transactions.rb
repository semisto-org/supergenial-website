class AdminMcp::BankTransactions::ClassifyBankTransactions < AdminMcp::Tool
  description "Put unmatched bank movements in a category when no invoice explains them (salary, taxes, bank fees, internal " \
              "transfer…). All or nothing. Undo with unmatch_bank_transaction."
  writes!
  input_schema(properties: {
    ids: { type: "array", items: { type: "integer" }, minItems: 1, maxItems: 100 },
    category: { type: "string", enum: BankTransaction::CATEGORIES.keys }
  }, required: %w[ ids category ])

  class << self
    private
      def perform(ids:, category:)
        transactions = BankTransaction.transaction do
          ids.uniq.map do |id|
            transaction = find(BankTransaction, id)
            raise ArgumentError, "Bank transaction #{id} is already #{transaction.status}, nothing was changed." unless transaction.unmatched?
            transaction.tap { transaction.ignore!(category) }
          end
        end
        { bank_transactions: transactions.map { |transaction| AdminMcp::Serializer.bank_transaction(transaction) } }
      end
  end
end
