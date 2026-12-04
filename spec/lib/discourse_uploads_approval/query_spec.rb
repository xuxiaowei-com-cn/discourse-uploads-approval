# frozen_string_literal: true

require "rails_helper"

RSpec.describe DiscourseUploadsApproval::Query do
  fab!(:user) { Fabricate(:user, trust_level: 0) }
  fab!(:admin)

  before do
    @original_authorized_extensions = SiteSetting.authorized_extensions
    SiteSetting.authorized_extensions = "#{@original_authorized_extensions}|pdf"
    SiteSetting.uploads_approval_enabled = true
    SiteSetting.uploads_approval_exempt_staff = true
    SiteSetting.uploads_approval_exempt_groups = ""
    SiteSetting.uploads_approval_exempt_usernames = ""
    SiteSetting.uploads_approval_exempt_min_trust_level = "none"
    SiteSetting.uploads_approval_exempt_extensions = ""
    SiteSetting.uploads_approval_review_scope = "all"
  end

  after { SiteSetting.authorized_extensions = @original_authorized_extensions }

  let!(:image) do
    Fabricate(:upload, user: user, original_filename: "image.png")
  end
  let!(:attachment) do
    Fabricate(
      :upload,
      user: user,
      original_filename: "file.pdf",
      extension: "pdf"
    )
  end
  let!(:staff_upload) do
    Fabricate(:upload, user: admin, original_filename: "staff.png")
  end

  def needs_review_ids
    described_class.apply_status(
      described_class.with_review,
      "needs_review"
    ).pluck(:id)
  end

  it "includes historical uploads without a record" do
    expect(needs_review_ids).to include(image.id, attachment.id)
  end

  it "excludes staff uploads" do
    expect(needs_review_ids).not_to include(staff_upload.id)
  end

  it "shows pending records even after the user becomes exempt" do
    DiscourseUploadsApproval::Review.create!(
      upload_id: image.id,
      user_id: user.id,
      status: "pending"
    )
    SiteSetting.uploads_approval_exempt_usernames = user.username

    expect(needs_review_ids).to include(image.id)
  end

  it "matches a partial username for live username search" do
    partial = user.username.first(3)

    ids =
      described_class.apply_filters(
        described_class.base,
        username: partial
      ).pluck(:id)

    expect(ids).to include(image.id, attachment.id)
    expect(ids).not_to include(staff_upload.id)
  end

  it "filters by file type" do
    images =
      described_class.apply_file_type(described_class.base, "images").pluck(:id)
    attachments =
      described_class.apply_file_type(
        described_class.base,
        "attachments"
      ).pluck(:id)

    expect(images).to include(image.id)
    expect(images).not_to include(attachment.id)
    expect(attachments).to include(attachment.id)
  end

  it "supports the images review scope for unreviewed uploads" do
    SiteSetting.uploads_approval_review_scope = "images"

    expect(needs_review_ids).to include(image.id)
    expect(needs_review_ids).not_to include(attachment.id)
  end
end
