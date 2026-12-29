require "test_helper"

class CollaboratorAccountTest < ActiveSupport::TestCase
  setup do
    @collaborator = users(:collaborator)
    invoices(:site).update!(collaborator: @collaborator)
  end

  test "balance is revenue minus what the purchases really cost" do
    # 100 € excluding VAT, 21 € of VAT of which half is deductible.
    purchase_invoices(:belgian_email).update!(collaborator: @collaborator, vat_deductible_percent: 50)
    account = CollaboratorAccount.new(@collaborator, year: 2026)

    assert_equal 650, account.revenue
    assert_equal 110.5, account.expenses
    assert_equal 539.5, account.balance
    assert_equal 0, account.outstanding
  end

  test "reverse-charged VAT costs nothing when deductible" do
    assert_equal 150, purchase_invoices(:ai_september).net_cost
  end

  test "credit notes reduce both sides" do
    purchase_invoices(:belgian_email).update!(collaborator: @collaborator, kind: "credit_note")
    assert_equal(-100, CollaboratorAccount.new(@collaborator, year: 2026).expenses)
  end

  test "drafts and other people's documents are ignored, other years only count in the total" do
    Invoice.create!(client: clients(:silvea), label: "Draft", issued_on: "2026-05-01", amount: 999, collaborator: @collaborator)
    Invoice.create!(client: clients(:silvea), label: "Old", issued_on: "2025-05-01", amount: 40, status: "issued", source: "okioki", collaborator: @collaborator)
    account = CollaboratorAccount.new(@collaborator, year: 2026)

    assert_equal 650, account.revenue
    assert_equal 0, account.expenses
    assert_equal 690, account.total_balance
    assert_includes account.years, 2025
  end

  test "an undated purchase counts in the year it arrived" do
    PurchaseInvoice.create!(amount: 30, collaborator: @collaborator)
    assert_equal 30, CollaboratorAccount.new(@collaborator).expenses
  end

  test "only collaborators can be tagged" do
    assert_not invoices(:site).update(collaborator: users(:accountant))
  end

  test "credit notes and copies keep the collaborator" do
    invoice = Invoice.new(client: clients(:silvea), label: "Editing", collaborator: @collaborator)
    assert_equal @collaborator, invoice.build_credit_note.collaborator
    assert_equal @collaborator, invoice.build_duplicate.collaborator
  end

  test "a collaborator with tagged documents cannot be destroyed" do
    assert_not @collaborator.destroy
    assert User.exists?(@collaborator.id)
  end
end
