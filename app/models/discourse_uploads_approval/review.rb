# frozen_string_literal: true

module ::DiscourseUploadsApproval
  class Review < ActiveRecord::Base
    self.table_name = "uploads_approval_reviews"

    STATUSES = %w[pending approved rejected exempt].freeze

    belongs_to :upload, optional: true
    belongs_to :user, optional: true
    belongs_to :reviewer, class_name: "User", optional: true
    has_many :logs,
             class_name: "DiscourseUploadsApproval::Log",
             foreign_key: :review_id,
             dependent: :destroy

    enum :status,
         {
           pending: "pending",
           approved: "approved",
           rejected: "rejected",
           exempt: "exempt"
         }

    validates :upload_id, presence: true, uniqueness: true
    validates :status, presence: true, inclusion: { in: STATUSES }
    validate :reject_reason_presence,
             if: -> do
               rejected? && (new_record? || will_save_change_to_status?)
             end

    def self.find_or_initialize_for(upload)
      review = find_or_initialize_by(upload_id: upload.id)
      review.user_id ||= upload.user_id
      review
    end

    def self.approve!(upload, reviewer, reason: nil)
      review = find_or_initialize_for(upload)
      previous_status = review.persisted? ? review.status : "unreviewed"

      review.assign_attributes(
        status: "approved",
        reviewer: reviewer,
        reviewed_at: Time.zone.now,
        reject_reason: nil
      )
      review.save!
      review.log_action!(
        "approve",
        previous_status,
        "approved",
        reviewer,
        reason
      )

      review
    end

    def self.reject!(upload, reviewer, reason:)
      review = find_or_initialize_for(upload)
      previous_status = review.persisted? ? review.status : "unreviewed"

      review.assign_attributes(
        status: "rejected",
        reviewer: reviewer,
        reviewed_at: Time.zone.now,
        reject_reason: reason
      )
      review.save!
      review.log_action!(
        "reject",
        previous_status,
        "rejected",
        reviewer,
        reason
      )

      review
    end

    def self.reopen!(upload, reviewer, reason: nil)
      review = find_or_initialize_for(upload)
      previous_status = review.persisted? ? review.status : "unreviewed"

      review.assign_attributes(
        status: "pending",
        reviewer: reviewer,
        reviewed_at: nil,
        reject_reason: nil
      )
      review.save!
      review.log_action!("reopen", previous_status, "pending", reviewer, reason)

      review
    end

    def log_action!(action, from_status, to_status, reviewer, reason = nil)
      logs.create!(
        upload_id: upload_id,
        reviewer_id: reviewer&.id,
        action: action,
        from_status: from_status,
        to_status: to_status,
        reason: reason
      )
    end

    def delete_file!(reviewer, reason: nil)
      if !SiteSetting.uploads_approval_allow_file_deletion
        raise Discourse::InvalidAccess
      end

      upload = self.upload
      raise Discourse::NotFound if upload.blank?

      if upload.url.present?
        begin
          Discourse.store.remove_upload(upload)
        rescue => e
          Rails.logger.warn(
            "[uploads_approval] failed to remove upload #{upload.id}: #{e.class}: #{e.message}"
          )
          raise
        end
      end

      update!(file_deleted_at: Time.zone.now)
      log_action!("delete_file", status, status, reviewer, reason)
    end

    def file_deleted?
      file_deleted_at.present?
    end

    private

    def reject_reason_presence
      return if !SiteSetting.uploads_approval_reject_reason_required
      return if reject_reason.present?

      errors.add(
        :reject_reason,
        I18n.t("uploads_approval.errors.reason_required")
      )
    end
  end
end

# == Schema Information
#
# Table name: uploads_approval_reviews
#
#  id               :bigint           not null, primary key
#  exemption_reason :string
#  file_deleted_at  :datetime
#  reject_reason    :text
#  reviewed_at      :datetime
#  source           :string
#  status           :string           default("pending"), not null
#  created_at       :datetime         not null
#  updated_at       :datetime         not null
#  reviewer_id      :bigint
#  upload_id        :bigint           not null
#  user_id          :bigint
#
# Indexes
#
#  index_uploads_approval_reviews_on_reviewed_at            (reviewed_at)
#  index_uploads_approval_reviews_on_reviewer_id            (reviewer_id)
#  index_uploads_approval_reviews_on_status_and_created_at  (status,created_at)
#  index_uploads_approval_reviews_on_upload_id              (upload_id) UNIQUE
#  index_uploads_approval_reviews_on_user_id                (user_id)
#
