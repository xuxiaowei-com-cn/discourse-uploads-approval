# frozen_string_literal: true

require "rails_helper"

RSpec.describe DiscourseUploadsApproval::Registrar do
  fab!(:user) { Fabricate(:user, trust_level: 0) }
  fab!(:upload) do
    Fabricate(:upload, user: user, original_filename: "photo.png")
  end

  before do
    SiteSetting.uploads_approval_enabled = true
    SiteSetting.uploads_approval_exempt_staff = true
    SiteSetting.uploads_approval_exempt_groups = ""
    SiteSetting.uploads_approval_exempt_usernames = ""
    SiteSetting.uploads_approval_exempt_min_trust_level = "none"
    SiteSetting.uploads_approval_exempt_extensions = ""
    SiteSetting.uploads_approval_review_scope = "all"
  end

  it "creates a pending review record" do
    described_class.call(upload, source: "composer")

    review = DiscourseUploadsApproval::Review.find_by(upload_id: upload.id)
    expect(review).to have_attributes(
      status: "pending",
      user_id: user.id,
      source: "composer"
    )
  end

  it "does not duplicate records" do
    described_class.call(upload)
    described_class.call(upload)

    expect(
      DiscourseUploadsApproval::Review.where(upload_id: upload.id).count
    ).to eq(1)
  end

  it "records exempt uploads with a reason" do
    SiteSetting.uploads_approval_exempt_usernames = user.username
    described_class.call(upload)

    expect(
      DiscourseUploadsApproval::Review.find_by(upload_id: upload.id)
    ).to have_attributes(status: "exempt", exemption_reason: "username")
  end

  it "does nothing when the plugin is disabled" do
    SiteSetting.uploads_approval_enabled = false
    described_class.call(upload)

    expect(
      DiscourseUploadsApproval::Review.find_by(upload_id: upload.id)
    ).to be_nil
  end
end
