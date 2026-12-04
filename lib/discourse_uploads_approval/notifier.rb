# frozen_string_literal: true

module ::DiscourseUploadsApproval
  module Notifier
    module_function

    # Sends a plain private message to the uploader. Failures are logged and
    # reported as false so that a notification problem never rolls back the
    # review decision.
    def notify_rejected(upload, reviewer:, reason:, file_deleted:)
      user = upload.user
      return false if user.blank? || user.staged? || user.bot?
      return false if reviewer.present? && reviewer.id == user.id
      return false if !SiteSetting.uploads_approval_allow_notify_uploader

      title, body =
        I18n.with_locale(user.effective_locale) do
          file_status =
            I18n.t(
              (
                if file_deleted
                  "uploads_approval.notifications.rejected.file_deleted"
                else
                  "uploads_approval.notifications.rejected.file_kept"
                end
              )
            )
          reason_text =
            reason.presence ||
              I18n.t("uploads_approval.notifications.rejected.no_reason")

          [
            I18n.t("uploads_approval.notifications.rejected.title"),
            I18n.t(
              "uploads_approval.notifications.rejected.body",
              filename: upload.original_filename,
              url: relative_url(upload),
              reason: reason_text,
              file_status: file_status
            )
          ]
        end

      PostCreator.create!(
        Discourse.system_user,
        archetype: Archetype.private_message,
        target_usernames: user.username,
        title:
          title.truncate(SiteSetting.max_topic_title_length, separator: /\s/),
        raw: body
      )

      true
    rescue => e
      Rails.logger.warn(
        "[uploads_approval] failed to notify uploader for upload #{upload&.id}: #{e.class}: #{e.message}"
      )
      false
    end

    # Never expose the site host in notifications; use the path only.
    def relative_url(upload)
      url = upload.url.presence || upload.short_path
      return "" if url.blank?
      return url if url.start_with?("/") && !url.start_with?("//")

      uri = URI.parse(url)
      path = uri.path.to_s
      path = "#{path}?#{uri.query}" if uri.query.present?
      path
    rescue URI::Error
      ""
    end
  end
end
