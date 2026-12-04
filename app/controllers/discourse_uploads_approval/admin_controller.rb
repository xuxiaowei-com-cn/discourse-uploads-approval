# frozen_string_literal: true

module ::DiscourseUploadsApproval
  class AdminController < ::Admin::AdminController
    requires_plugin "discourse-uploads-approval"

    ALLOWED_STATUSES = %w[
      needs_review
      all
      unreviewed
      pending
      approved
      rejected
      exempt
    ].freeze
    ALLOWED_FILE_TYPES = %w[all images attachments].freeze

    # Serves the Ember admin route. The actual UI is under admin/assets.
    def page
      respond_to do |format|
        format.html { render body: nil }
        format.json { raise Discourse::NotFound }
      end
    end

    def index
      scope = filtered_scope
      total = scope.count
      page = [params[:page].to_i, 1].max
      per_page = per_page_value

      uploads =
        scope
          .includes(:user)
          .order("uploads.created_at DESC, uploads.id DESC")
          .offset((page - 1) * per_page)
          .limit(per_page)

      reviews =
        Review
          .where(upload_id: uploads.map(&:id))
          .includes(:reviewer)
          .index_by(&:upload_id)

      render json: {
               uploads:
                 uploads.map { |upload|
                   serialize_upload(upload, reviews[upload.id])
                 },
               total: total,
               page: page,
               per_page: per_page,
               stats: stats,
               scan: HistoryScanner.status,
               allow_file_deletion:
                 SiteSetting.uploads_approval_allow_file_deletion,
               allow_notify_uploader:
                 SiteSetting.uploads_approval_allow_notify_uploader,
               reject_reason_required:
                 SiteSetting.uploads_approval_reject_reason_required
             }
    end

    def logs
      upload = Upload.find(params[:upload_id])
      logs =
        Log
          .where(upload_id: upload.id)
          .includes(:reviewer)
          .order(created_at: :desc)
          .limit(100)

      render json: { logs: logs.map { |log| serialize_log(log) } }
    end

    def approve
      upload = Upload.find(params[:upload_id])
      review = Review.approve!(upload, current_user, reason: params[:reason])

      render json: { success: true, upload: serialize_upload(upload, review) }
    rescue ActiveRecord::RecordInvalid => e
      render_json_error(e.record.errors.full_messages.join(", "), status: 422)
    end

    def reject
      upload = Upload.find(params[:upload_id])
      reason = params[:reason].to_s.strip
      delete_file = ActiveModel::Type::Boolean.new.cast(params[:delete_file])
      notify_uploader =
        ActiveModel::Type::Boolean.new.cast(params[:notify_uploader])

      if SiteSetting.uploads_approval_reject_reason_required && reason.blank?
        return(
          render_json_error(
            I18n.t("uploads_approval.errors.reason_required"),
            status: 422
          )
        )
      end

      if delete_file && !SiteSetting.uploads_approval_allow_file_deletion
        return(
          render_json_error(
            I18n.t("uploads_approval.errors.file_deletion_disabled"),
            status: 403
          )
        )
      end

      review = Review.reject!(upload, current_user, reason: reason)

      delete_error = nil
      if delete_file
        begin
          review.delete_file!(current_user, reason: reason)
        rescue => e
          delete_error = e.message
          Rails.logger.warn(
            "[uploads_approval] failed to delete file while rejecting upload #{upload.id}: #{e.class}: #{e.message}"
          )
        end
      end

      notified = false
      if notify_uploader && SiteSetting.uploads_approval_allow_notify_uploader
        notified =
          Notifier.notify_rejected(
            upload,
            reviewer: current_user,
            reason: reason,
            file_deleted: review.reload.file_deleted?
          )
      end

      render json: {
               success: true,
               upload: serialize_upload(upload, review),
               notified: notified,
               delete_error: delete_error
             }
    rescue ActiveRecord::RecordInvalid => e
      render_json_error(e.record.errors.full_messages.join(", "), status: 422)
    end

    def reopen
      upload = Upload.find(params[:upload_id])
      review = Review.reopen!(upload, current_user, reason: params[:reason])

      render json: { success: true, upload: serialize_upload(upload, review) }
    rescue ActiveRecord::RecordInvalid => e
      render_json_error(e.record.errors.full_messages.join(", "), status: 422)
    end

    def destroy_file
      if !SiteSetting.uploads_approval_allow_file_deletion
        return(
          render_json_error(
            I18n.t("uploads_approval.errors.file_deletion_disabled"),
            status: 403
          )
        )
      end

      upload = Upload.find(params[:upload_id])
      review = Review.find_or_initialize_for(upload)
      review.save! if review.new_record?
      review.delete_file!(current_user, reason: params[:reason])

      render json: { success: true, upload: serialize_upload(upload, review) }
    rescue => e
      Rails.logger.warn(
        "[uploads_approval] failed to delete file for upload #{params[:upload_id]}: #{e.class}: #{e.message}"
      )
      render_json_error(e.message, status: 422)
    end

    def scan_preview
      render json: { count: HistoryScanner.preview(scan_params) }
    end

    def scan_status
      render json: { scan: HistoryScanner.status }
    end

    def scan
      result = HistoryScanner.start!(scan_params, started_by: current_user)
      render json: result
    end

    private

    def filtered_scope
      scope = Query.with_review(Query.base)
      scope = Query.apply_filters(scope, filter_params)
      Query.apply_status(scope, status_value)
    end

    def status_value
      status = params[:status].to_s
      ALLOWED_STATUSES.include?(status) ? status : "needs_review"
    end

    def file_type_value
      file_type = params[:file_type].to_s
      ALLOWED_FILE_TYPES.include?(file_type) ? file_type : "all"
    end

    def filter_params
      {
        from: parse_time(params[:from], end_of_day: false),
        to: parse_time(params[:to], end_of_day: true),
        username: params[:username].presence,
        q: params[:q].presence,
        file_type: file_type_value
      }
    end

    def scan_params
      {
        from: parse_time(params[:from], end_of_day: false)&.iso8601,
        to: parse_time(params[:to], end_of_day: true)&.iso8601,
        username: params[:username].presence,
        q: params[:q].presence,
        file_type: file_type_value
      }.compact
    end

    def parse_time(value, end_of_day:)
      return nil if value.blank?

      time = Time.zone.parse(value.to_s)
      return nil if time.blank?

      end_of_day ? time.end_of_day : time.beginning_of_day
    rescue ArgumentError
      nil
    end

    def per_page_value
      value = params[:per_page].to_i
      return SiteSetting.uploads_approval_page_size if value <= 0

      [[value, 10].max, 200].min
    end

    def stats
      pending_count = Review.pending.count
      unreviewed_count =
        Query.apply_status(Query.with_review(Query.base), "unreviewed").count

      {
        total: Query.base.count,
        today:
          Query
            .base
            .where("uploads.created_at >= ?", Time.zone.now.beginning_of_day)
            .count,
        pending: pending_count,
        unreviewed: unreviewed_count,
        needs_review: pending_count + unreviewed_count,
        approved: Review.approved.count,
        rejected: Review.rejected.count,
        exempt: Review.exempt.count
      }
    end

    def serialize_upload(upload, review)
      {
        id: upload.id,
        review_id: review&.id,
        status: review&.status || "unreviewed",
        original_filename: upload.original_filename,
        filesize: upload.filesize,
        human_filesize:
          ActiveSupport::NumberHelper.number_to_human_size(upload.filesize),
        extension: upload.extension,
        width: upload.width,
        height: upload.height,
        image: Query.image?(upload),
        url: upload.url,
        short_url: upload.short_url,
        created_at: upload.created_at&.iso8601,
        user: serialize_user(upload.user),
        reviewer: serialize_user(review&.reviewer),
        reviewed_at: review&.reviewed_at&.iso8601,
        reject_reason: review&.reject_reason,
        exemption_reason: review&.exemption_reason,
        source: review&.source,
        file_deleted: review&.file_deleted_at.present?,
        file_deleted_at: review&.file_deleted_at&.iso8601,
        allow_file_deletion: SiteSetting.uploads_approval_allow_file_deletion
      }
    end

    def serialize_user(user)
      return nil if user.blank?

      {
        id: user.id,
        username: user.username,
        name: user.name,
        avatar_template: user.avatar_template,
        trust_level: user.trust_level,
        admin: user.admin?,
        moderator: user.moderator?
      }
    end

    def serialize_log(log)
      {
        id: log.id,
        action: log.action,
        from_status: log.from_status,
        to_status: log.to_status,
        reason: log.reason,
        created_at: log.created_at&.iso8601,
        reviewer: serialize_user(log.reviewer)
      }
    end
  end
end
