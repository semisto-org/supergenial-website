require "test_helper"

class CollaboratorAccessTest < ActionDispatch::IntegrationTest
  OPEN_ROUTES = %w[ sessions two_factors two_factor_setups collaborators#show ].freeze

  setup do
    @collaborator = users(:collaborator)
    invoices(:site).update!(collaborator: @collaborator, notes: "Internal note")
    purchase_invoices(:belgian_email).update!(collaborator: @collaborator)
  end

  # Default deny: a new controller is closed to collaborators without anyone thinking about it.
  test "every page of the admin sends a collaborator back to their dashboard" do
    sign_in_as @collaborator
    checked = Rails.application.routes.routes.count do |route|
      controller, action = route.defaults.values_at(:controller, :action)
      next if controller.nil? || !"#{controller}_controller".camelize.safe_constantize&.<=(ApplicationController)
      next if OPEN_ROUTES.include?(controller) || OPEN_ROUTES.include?("#{controller}##{action}")

      path = route.format(route.required_parts.index_with("1"))
      public_send(route.verb.downcase, path)
      assert_redirected_to collaborator_path(@collaborator), "#{route.verb} #{path}"
    end
    assert_operator checked, :>, 100
  end

  test "a collaborator sees their documents and nothing else" do
    sign_in_as @collaborator
    get collaborator_path(@collaborator, year: 2026)
    assert_response :success
    assert_select "td", text: /Site web/
    assert_select "td", text: suppliers(:belgian).name
    assert_select "td", text: suppliers(:hoster).name, count: 0
    assert_no_match "Internal note", response.body
    assert_select "main a[href^='/invoices']", count: 0
    assert_select ".sidebar a", count: 2
    assert_no_match "command-palette", response.body
  end

  test "a collaborator cannot open the dashboard of another one" do
    other = User.create!(email_address: "other@example.com", password: "password", role: "collaborator", name: "Other")
    sign_in_as @collaborator
    get collaborator_path(other)
    assert_redirected_to collaborator_path(@collaborator)
  end

  test "a collaborator can sign out" do
    sign_in_as @collaborator
    delete session_path
    assert_redirected_to new_session_path
  end

  test "a collaborator has to set up two-factor authentication first" do
    @collaborator.reset_two_factor!
    sign_in_as @collaborator
    get collaborator_path(@collaborator)
    assert_redirected_to two_factor_setup_path
    follow_redirect!
    assert_response :success
  end

  test "a token issued before the role changed no longer opens the MCP server" do
    client = Oauth::Client.create!(name: "Claude", redirect_uris: [ "https://claude.ai/callback" ])
    token = Oauth::Token.issue!(client:, user: @collaborator)
    post mcp_path, params: { jsonrpc: "2.0", id: 1, method: "tools/list" }, as: :json,
                   headers: { "Authorization" => "Bearer #{token.access_token}" }
    assert_response :unauthorized
  end

  test "an admin tags issued invoices and booked purchases, and opens the dashboard" do
    invoice = issued_admin_invoice
    sign_in_as users(:one)
    patch invoice_path(invoice), params: { invoice: { collaborator_id: @collaborator.id } }
    assert_equal @collaborator, invoice.reload.collaborator

    purchase = purchase_invoices(:hosting_october)
    patch purchase_invoice_path(purchase), params: { purchase_invoice: { collaborator_id: @collaborator.id } }
    assert_equal @collaborator, purchase.reload.collaborator

    [ collaborators_path, collaborator_path(@collaborator), invoice_path(invoice), new_invoice_path, purchase_invoice_path(purchase),
      edit_purchase_invoice_path(purchase), invoices_path(year: 2026), purchase_invoices_path, new_user_path(role: "collaborator") ].each do |path|
      get path
      assert_response :success, path
    end
  end

  test "an admin cannot delete a collaborator with tagged documents" do
    sign_in_as users(:one)
    delete user_path(@collaborator)
    assert_redirected_to users_path
    assert User.exists?(@collaborator.id)
  end

  test "the accountant reads the dashboards without tagging" do
    sign_in_as users(:accountant)
    [ collaborators_path, collaborator_path(@collaborator), invoice_path(invoices(:site)) ].each do |path|
      get path
      assert_response :success, path
    end
    patch invoice_path(invoices(:site)), params: { invoice: { collaborator_id: "" } }
    assert_equal @collaborator, invoices(:site).reload.collaborator
  end

  test "documents are tagged and untagged through MCP" do
    context = { user: users(:one) }
    result = AdminMcp::Collaborators::TagDocuments.call(server_context: context, collaborator_id: @collaborator.id,
                                                        purchase_invoice_ids: [ purchase_invoices(:hosting_october).id ])
    assert_not result.error?
    listed = AdminMcp::Collaborators::ListCollaborators.call(server_context: context, year: 2026).structured_content[:collaborators].sole
    assert_equal [ 650.0, 150.0, 500.0 ], listed.values_at(:revenue, :expenses, :balance)

    AdminMcp::Collaborators::TagDocuments.call(server_context: context, collaborator_id: nil, invoice_ids: [ invoices(:site).id ])
    assert_nil invoices(:site).reload.collaborator
    assert AdminMcp::Collaborators::TagDocuments.call(server_context: context, collaborator_id: users(:accountant).id, invoice_ids: [ invoices(:site).id ]).error?
  end

  private
    def issued_admin_invoice
      invoice = Invoice.new(client: clients(:silvea), label: "Editing", issued_on: "2026-12-01")
      invoice.lines.build(description: "Editing", quantity: 1, unit_price: 100, vat_rate: 21)
      invoice.save!
      invoice.update!(status: "issued", number: "2026-900")
      invoice
    end
end
