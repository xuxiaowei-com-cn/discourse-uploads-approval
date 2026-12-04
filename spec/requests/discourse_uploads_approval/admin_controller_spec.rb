# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Uploads approval admin API" do
  fab!(:admin)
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
    SiteSetting.uploads_approval_allow_file_deletion = false
    SiteSetting.uploads_approval_allow_notify_uploader = true
  end

  describe "GET /admin/plugins/discourse-uploads-approval/api/uploads" do
    it "lists historical and pending uploads for admins" do
      sign_in(admin)

      get "/admin/plugins/discourse-uploads-approval/api/uploads.json"

      expect(response.status).to eq(200)
      json = response.parsed_body
      expect(json["uploads"].map { |row| row["id"] }).to include(upload.id)
      expect(
        json["uploads"].find { |row| row["id"] == upload.id }["status"]
      ).to eq("unreviewed")
      expect(json["stats"]["total"]).to be >= 1
    end

    it "denies non-staff users" do
      sign_in(user)

      get "/admin/plugins/discourse-uploads-approval/api/uploads.json"

      expect(response.status).to eq(403)
    end
  end

  describe "review actions" do
    before { sign_in(admin) }

    it "approves an upload" do
      post "/admin/plugins/discourse-uploads-approval/api/uploads/#{upload.id}/approve.json"

      expect(response.status).to eq(200)
      expect(
        DiscourseUploadsApproval::Review.find_by(upload_id: upload.id).status
      ).to eq("approved")
    end

    it "requires a rejection reason" do
      post "/admin/plugins/discourse-uploads-approval/api/uploads/#{upload.id}/reject.json",
           params: {
             reason: ""
           }

      expect(response.status).to eq(422)
      expect(
        DiscourseUploadsApproval::Review.find_by(upload_id: upload.id)
      ).to be_nil
    end

    it "rejects an upload with a reason" do
      post "/admin/plugins/discourse-uploads-approval/api/uploads/#{upload.id}/reject.json",
           params: {
             reason: "违规内容"
           }

      expect(response.status).to eq(200)
      review = DiscourseUploadsApproval::Review.find_by(upload_id: upload.id)
      expect(review).to have_attributes(
        status: "rejected",
        reject_reason: "违规内容"
      )
    end

    it "can delete the file and notify the uploader when rejecting" do
      SiteSetting.uploads_approval_allow_file_deletion = true
      upload.update_column(
        :url,
        "/uploads/default/original/1X/request-test.png"
      )
      store = FileStore::LocalStore.new
      Discourse.stubs(:store).returns(store)
      store.expects(:remove_upload).with(upload)
      DiscourseUploadsApproval::Notifier.expects(:notify_rejected).returns(true)

      post "/admin/plugins/discourse-uploads-approval/api/uploads/#{upload.id}/reject.json",
           params: {
             reason: "违规内容",
             delete_file: true,
             notify_uploader: true
           }

      expect(response.status).to eq(200)
      review = DiscourseUploadsApproval::Review.find_by(upload_id: upload.id)
      expect(review.status).to eq("rejected")
      expect(review.file_deleted?).to eq(true)
      expect(response.parsed_body["notified"]).to eq(true)
    end

    it "refuses to delete the file when file deletion is disabled" do
      post "/admin/plugins/discourse-uploads-approval/api/uploads/#{upload.id}/reject.json",
           params: {
             reason: "违规内容",
             delete_file: true
           }

      expect(response.status).to eq(403)
      expect(
        DiscourseUploadsApproval::Review.find_by(upload_id: upload.id)
      ).to be_nil
    end

    it "reopens a reviewed upload" do
      DiscourseUploadsApproval::Review.approve!(upload, admin)

      post "/admin/plugins/discourse-uploads-approval/api/uploads/#{upload.id}/reopen.json"

      expect(response.status).to eq(200)
      expect(
        DiscourseUploadsApproval::Review.find_by(upload_id: upload.id).status
      ).to eq("pending")
    end

    it "refuses to delete files when the setting is disabled" do
      delete "/admin/plugins/discourse-uploads-approval/api/uploads/#{upload.id}/file.json"

      expect(response.status).to eq(403)
    end
  end

  describe "historical scan" do
    before { sign_in(admin) }

    it "returns a preview count" do
      get "/admin/plugins/discourse-uploads-approval/api/scan/preview.json"

      expect(response.status).to eq(200)
      expect(response.parsed_body["count"]).to be >= 1
    end
  end
end
