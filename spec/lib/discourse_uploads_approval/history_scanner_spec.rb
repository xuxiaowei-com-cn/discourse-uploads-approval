# frozen_string_literal: true

require "rails_helper"

RSpec.describe DiscourseUploadsApproval::HistoryScanner do
  fab!(:user) { Fabricate(:user, trust_level: 0) }
  fab!(:upload) do
    Fabricate(:upload, user: user, original_filename: "history.png")
  end

  before do
    SiteSetting.uploads_approval_enabled = true
    SiteSetting.uploads_approval_exempt_staff = true
    SiteSetting.uploads_approval_exempt_groups = ""
    SiteSetting.uploads_approval_exempt_usernames = ""
    SiteSetting.uploads_approval_exempt_min_trust_level = "none"
    SiteSetting.uploads_approval_exempt_extensions = ""
    SiteSetting.uploads_approval_review_scope = "all"
    SiteSetting.uploads_approval_scan_batch_size = 500
    PluginStore.set(
      DiscourseUploadsApproval::PLUGIN_NAME,
      DiscourseUploadsApproval::HistoryScanner::KEY,
      { "state" => "idle" }
    )
  end

  after do
    PluginStore.set(
      DiscourseUploadsApproval::PLUGIN_NAME,
      DiscourseUploadsApproval::HistoryScanner::KEY,
      { "state" => "idle" }
    )
  end

  it "creates a pending record for an eligible historical upload" do
    result = described_class.start!({})
    expect(result[:started]).to eq(true)

    state = described_class.status
    described_class.process_batch(
      filters: state["filters"].symbolize_keys,
      last_id: 0,
      processed: 0,
      created: 0,
      skipped: 0
    )

    review = DiscourseUploadsApproval::Review.find_by(upload_id: upload.id)
    expect(review).to have_attributes(status: "pending", source: "history")
    expect(described_class.status["state"]).to eq("completed")
  end

  it "is idempotent when run twice" do
    2.times do
      described_class.start!({})
      state = described_class.status
      described_class.process_batch(
        filters: state["filters"].symbolize_keys,
        last_id: 0,
        processed: 0,
        created: 0,
        skipped: 0
      )
    end

    expect(
      DiscourseUploadsApproval::Review.where(upload_id: upload.id).count
    ).to eq(1)
  end
end
