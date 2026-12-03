# frozen_string_literal: true

module ::DiscourseUploadsApproval
  module Registrar
    module_function

    # Records the review state for a successfully created upload. This is
    # deliberately best-effort: reviewing must never affect the upload itself.
    def call(upload, source: nil)
      return if !SiteSetting.uploads_approval_enabled
      return if !(upload.is_a?(::Upload) && upload.persisted?)
      return if upload.errors.present?
      return if Review.exists?(upload_id: upload.id)

      result = Classifier.call(upload, source: source)
      return if result.status == "skip"

      Review.create!(
        upload_id: upload.id,
        user_id: upload.user_id,
        status: result.status,
        source: source,
        exemption_reason: result.reason,
      )
    rescue ActiveRecord::RecordNotUnique
      # Another request/worker registered the upload first.
    rescue => e
      Rails.logger.warn(
        "[uploads_approval] failed to register upload #{upload&.id}: #{e.class}: #{e.message}",
      )
    end
  end
end
