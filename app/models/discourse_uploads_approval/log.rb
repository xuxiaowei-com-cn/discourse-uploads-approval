# frozen_string_literal: true

module ::DiscourseUploadsApproval
  class Log < ActiveRecord::Base
    self.table_name = "uploads_approval_logs"

    ACTIONS = %w[approve reject reopen delete_file].freeze

    belongs_to :review,
               class_name: "DiscourseUploadsApproval::Review",
               optional: true
    belongs_to :upload, optional: true
    belongs_to :reviewer, class_name: "User", optional: true

    validates :action, presence: true, inclusion: { in: ACTIONS }
    validates :upload_id, presence: true
  end
end

# == Schema Information
#
# Table name: uploads_approval_logs
#
#  id          :bigint           not null, primary key
#  action      :string           not null
#  from_status :string
#  reason      :text
#  to_status   :string
#  created_at  :datetime         not null
#  updated_at  :datetime         not null
#  review_id   :bigint
#  reviewer_id :bigint
#  upload_id   :bigint           not null
#
# Indexes
#
#  index_uploads_approval_logs_on_review_id                 (review_id)
#  index_uploads_approval_logs_on_reviewer_id               (reviewer_id)
#  index_uploads_approval_logs_on_upload_id_and_created_at  (upload_id,created_at)
#
