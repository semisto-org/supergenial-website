# Where a collaborator stands: what Super Génial invoiced for their work, minus what it bought for them.
# Revenue excludes VAT. Expenses are what the company really bears: excluding VAT, plus the VAT it cannot deduct.
# Drafts are not counted: they can still change or disappear.
class CollaboratorAccount
  attr_reader :collaborator, :year

  def initialize(collaborator, year: Date.current.year)
    @collaborator = collaborator
    @year = year
  end

  def invoices = all_invoices.select { |invoice| invoice.issued_on.year == year }

  def purchases = all_purchases.select { |purchase| purchase.dated_on.year == year }

  def revenue = invoices.sum(&:amount)

  def expenses = purchases.sum(&:net_cost)

  def balance = revenue - expenses

  # Invoiced this year, not paid by the client yet.
  def outstanding = invoices.reject(&:paid?).sum(&:amount)

  # Every year together.
  def total_balance = all_invoices.sum(&:amount) - all_purchases.sum(&:net_cost)

  # Years with documents, plus the current one, most recent first.
  def years
    (all_invoices.map { |invoice| invoice.issued_on.year } + all_purchases.map { |purchase| purchase.dated_on.year } + [ Date.current.year ])
      .uniq.sort.reverse
  end

  private
    def all_invoices = @all_invoices ||= collaborator.tagged_invoices.counted.includes(:client).recent.to_a

    def all_purchases
      @all_purchases ||= collaborator.tagged_purchase_invoices.includes(:supplier, :expense_category).recent.to_a
    end
end
