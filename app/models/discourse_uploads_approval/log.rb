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
