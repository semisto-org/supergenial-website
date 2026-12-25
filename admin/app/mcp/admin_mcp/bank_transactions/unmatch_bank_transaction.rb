class AdminMcp::BankTransactions::UnmatchBankTransaction < AdminMcp::Tool
  description "Undo the reconciliation or the category of a bank movement: it goes back to the movements to reconcile, and the " \
              "document it paid becomes unpaid again if its payment date is the booking date of the movement."
  writes!(idempotent: true)
  input_schema(properties: { id: { type: "integer" } }, required: [ "id" ])

  class << self
    private
      def perform(id:)
        transaction = find(BankTransaction, id)
        transaction.unmatch!
        { bank_transaction: AdminMcp::Serializer.bank_transaction(transaction) }
      end
  end
end
