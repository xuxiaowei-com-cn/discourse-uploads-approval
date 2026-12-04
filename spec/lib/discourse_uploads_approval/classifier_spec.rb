# frozen_string_literal: true

require "rails_helper"

RSpec.describe DiscourseUploadsApproval::Classifier do
  fab!(:user) { Fabricate(:user, trust_level: 0) }
  fab!(:upload) do
    Fabricate(:upload, user: user, original_filename: "photo.png")
  end
  fab!(:group)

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

  it "marks a regular user's upload as pending" do
    expect(described_class.call(upload).status).to eq("pending")
  end

  it "does nothing when the plugin is disabled" do
    SiteSetting.uploads_approval_enabled = false

    expect(described_class.call(upload).status).to eq("skip")
  end

  it "exempts staff" do
    admin_upload =
      Fabricate(
        :upload,
        user: Fabricate(:admin),
        original_filename: "admin.png"
      )

    expect(described_class.call(admin_upload).reason).to eq("staff")
  end

  it "exempts configured usernames" do
    SiteSetting.uploads_approval_exempt_usernames = user.username

    expect(described_class.call(upload)).to have_attributes(
      status: "exempt",
      reason: "username"
    )
  end

  it "exempts configured groups" do
    GroupUser.create!(group: group, user: user)
    SiteSetting.uploads_approval_exempt_groups = group.id.to_s

    expect(described_class.call(upload)).to have_attributes(
      status: "exempt",
      reason: "group"
    )
  end

  it "exempts configured trust levels" do
    user.update!(trust_level: 3)
    SiteSetting.uploads_approval_exempt_min_trust_level = "3"

    expect(described_class.call(upload)).to have_attributes(
      status: "exempt",
      reason: "trust_level"
    )
  end

  it "exempts configured extensions" do
    SiteSetting.uploads_approval_exempt_extensions = "png"

    expect(described_class.call(upload)).to have_attributes(
      status: "exempt",
      reason: "extension"
    )
  end

  it "respects the images scope" do
    SiteSetting.uploads_approval_review_scope = "images"
    expect(described_class.call(upload).status).to eq("pending")

    attachment =
      Fabricate(
        :upload,
        user: user,
        original_filename: "document.pdf",
        extension: "pdf"
      )
    expect(described_class.call(attachment)).to have_attributes(
      status: "exempt",
      reason: "scope"
    )
  end
end
