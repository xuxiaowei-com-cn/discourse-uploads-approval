# frozen_string_literal: true

require "rails_helper"

RSpec.describe DiscourseUploadsApproval::Review do
  fab!(:upload)
  fab!(:admin)

  before do
    SiteSetting.uploads_approval_enabled = true
    SiteSetting.uploads_approval_reject_reason_required = true
    SiteSetting.uploads_approval_allow_file_deletion = false
  end

  describe ".approve!" do
    it "creates an approved review and action log" do
      review = described_class.approve!(upload, admin)

      expect(review).to be_persisted
      expect(review.status).to eq("approved")
      expect(review.reviewer).to eq(admin)
      expect(review.logs.last).to have_attributes(
        action: "approve",
        from_status: "unreviewed",
        to_status: "approved"
      )
    end
  end

  describe ".reject!" do
    it "requires a reason" do
      expect {
        described_class.reject!(upload, admin, reason: "")
      }.to raise_error(ActiveRecord::RecordInvalid)
    end

    it "records the rejection reason" do
      review = described_class.reject!(upload, admin, reason: "违规内容")

      expect(review.status).to eq("rejected")
      expect(review.reject_reason).to eq("违规内容")
      expect(review.logs.last.action).to eq("reject")
    end
  end

  describe ".reopen!" do
    it "returns an approved review to pending and keeps history" do
      described_class.approve!(upload, admin)
      review = described_class.reopen!(upload, admin, reason: "重新确认")

      expect(review.status).to eq("pending")
      expect(review.logs.last).to have_attributes(
        action: "reopen",
        from_status: "approved",
        to_status: "pending"
      )
    end
  end

  describe "#delete_file!" do
    it "is disabled by default" do
      review = described_class.approve!(upload, admin)

      expect { review.delete_file!(admin) }.to raise_error(
        Discourse::InvalidAccess
      )
    end

    it "removes the stored file and keeps the audit record when enabled" do
      SiteSetting.uploads_approval_allow_file_deletion = true
      upload.update_column(:url, "/uploads/default/original/1X/review-test.png")
      review = described_class.approve!(upload, admin)
      store = FileStore::LocalStore.new
      Discourse.stubs(:store).returns(store)
      store.expects(:remove_upload).with(upload)
      review.delete_file!(admin, reason: "违规")

      expect(review.reload.file_deleted?).to eq(true)
      expect(review.status).to eq("approved")
      expect(review.logs.last.action).to eq("delete_file")
    end
  end
end
