# frozen_string_literal: true

module ::DiscourseUploadsApproval
  module UploadExtension
    def self.included(base)
      base.has_one :uploads_approval_review,
                   class_name: "DiscourseUploadsApproval::Review",
                   foreign_key: :upload_id,
                   inverse_of: false,
                   dependent: nil
    end

    def uploads_approval_status
      uploads_approval_review&.status || "unreviewed"
    end

    def uploads_approval_pending?
      uploads_approval_review&.pending?
    end

    def uploads_approval_rejected?
      uploads_approval_review&.rejected?
    end
  end
end
