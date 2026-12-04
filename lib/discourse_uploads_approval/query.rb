# frozen_string_literal: true

module ::DiscourseUploadsApproval
  # Builds upload queries for the review page and the historical scan.
  #
  # The page is intentionally based on the core `uploads` table so that uploads
  # created before this plugin was enabled can be reviewed without an import
  # step. `unreviewed` is therefore a virtual status, not a database value.
  module Query
    IMAGE_EXTENSIONS = Classifier::IMAGE_EXTENSIONS

    module_function

    def base
      Upload
        .where("uploads.id > ?", Upload::SEEDED_ID_THRESHOLD)
        .where.not(user_id: nil)
        .joins(:user)
    end

    def with_review(scope = base)
      scope.left_joins(:uploads_approval_review)
    end

    def apply_filters(scope, params = {})
      params = params.to_h.symbolize_keys

      if params[:from].present?
        scope = scope.where("uploads.created_at >= ?", params[:from])
      end
      if params[:to].present?
        scope = scope.where("uploads.created_at <= ?", params[:to])
      end

      if params[:username].present?
        username =
          ActiveRecord::Base.sanitize_sql_like(
            params[:username].to_s.strip.first(100)
          )
        scope =
          scope.where(
            "users.username ILIKE ?",
            "%#{username}%"
          ) if username.present?
      end

      if params[:q].present?
        query =
          "%#{ActiveRecord::Base.sanitize_sql_like(params[:q].to_s.first(100))}%"
        scope =
          scope.where(
            "uploads.original_filename ILIKE :q OR users.username ILIKE :q",
            q: query
          )
      end

      apply_file_type(scope, params[:file_type])
    end

    def apply_file_type(scope, file_type)
      case file_type.to_s
      when "images"
        scope.where(
          "LOWER(COALESCE(uploads.extension, '')) IN (?)",
          IMAGE_EXTENSIONS
        )
      when "attachments"
        scope.where.not(
          "LOWER(COALESCE(uploads.extension, '')) IN (?)",
          IMAGE_EXTENSIONS
        )
      else
        scope
      end
    end

    def apply_status(scope, status)
      case status.to_s
      when "needs_review"
        pending = scope.where(uploads_approval_reviews: { status: "pending" })
        unreviewed =
          eligible_unreviewed(scope).where(
            uploads_approval_reviews: {
              id: nil
            }
          )
        pending.or(unreviewed)
      when "unreviewed"
        eligible_unreviewed(scope).where(uploads_approval_reviews: { id: nil })
      when "all"
        scope
      when "pending", "approved", "rejected", "exempt"
        scope.where(uploads_approval_reviews: { status: status })
      else
        scope.where(uploads_approval_reviews: { status: "pending" })
      end
    end

    # Applies the current exemption/scope settings to uploads that do not have
    # a review record yet. A pending record is always shown: it was created
    # while the user was eligible for review and should still be handled.
    def eligible_unreviewed(scope)
      if SiteSetting.uploads_approval_exempt_staff
        scope = scope.where("users.admin = FALSE AND users.moderator = FALSE")
      end

      group_ids = Classifier::Exemptions.group_ids
      if group_ids.present?
        scope =
          scope.where.not(
            user_id: GroupUser.where(group_id: group_ids).select(:user_id)
          )
      end

      usernames = Classifier::Exemptions.usernames
      if usernames.present?
        scope = scope.where.not("LOWER(users.username) IN (?)", usernames)
      end

      min_trust_level = Classifier::Exemptions.min_trust_level
      if min_trust_level
        scope = scope.where("users.trust_level < ?", min_trust_level)
      end

      extensions = Classifier::Exemptions.extensions
      if extensions.present?
        scope =
          scope.where.not(
            "LOWER(COALESCE(uploads.extension, '')) IN (?)",
            extensions
          )
      end

      apply_scope(scope)
    end

    def apply_scope(scope)
      case SiteSetting.uploads_approval_review_scope.to_s
      when "images"
        scope.where(
          "LOWER(COALESCE(uploads.extension, '')) IN (?)",
          IMAGE_EXTENSIONS
        )
      when "attachments"
        scope.where.not(
          "LOWER(COALESCE(uploads.extension, '')) IN (?)",
          IMAGE_EXTENSIONS
        )
      else
        scope
      end
    end

    def scan_scope(params = {})
      scope = with_review
      scope = apply_filters(scope, params)
      scope = eligible_unreviewed(scope)
      scope.where(uploads_approval_reviews: { id: nil })
    end

    def image?(upload)
      extension =
        File.extname(upload.original_filename.to_s).delete_prefix(".").downcase
      extension.present? && IMAGE_EXTENSIONS.include?(extension)
    end
  end
end
