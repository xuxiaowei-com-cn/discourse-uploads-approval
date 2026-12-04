# frozen_string_literal: true

module ::DiscourseUploadsApproval
  class Classifier
    Result = Struct.new(:status, :reason, keyword_init: true)

    IMAGE_EXTENSIONS =
      (FileHelper.supported_images.to_a + %w[heic heif avif]).uniq.freeze

    def self.call(upload, source: nil)
      return Result.new(status: "skip") if !SiteSetting.uploads_approval_enabled
      return Result.new(status: "skip") if upload.blank?

      user = upload.user
      return Result.new(status: "skip") if user.blank?

      if SiteSetting.uploads_approval_exempt_staff && user.staff?
        return Result.new(status: "exempt", reason: "staff")
      end

      if exempt_username?(user)
        return Result.new(status: "exempt", reason: "username")
      end

      if exempt_group?(user)
        return Result.new(status: "exempt", reason: "group")
      end

      if exempt_trust_level?(user)
        return Result.new(status: "exempt", reason: "trust_level")
      end

      return Result.new(status: "exempt", reason: "scope") if !in_scope?(upload)
      if exempt_extension?(upload)
        return Result.new(status: "exempt", reason: "extension")
      end

      Result.new(status: "pending")
    end

    def self.exempt_username?(user)
      Exemptions.usernames.include?(user.username.to_s.downcase)
    end

    def self.exempt_group?(user)
      group_ids = Exemptions.group_ids
      return false if group_ids.empty?

      user.in_any_groups?(group_ids)
    end

    def self.exempt_trust_level?(user)
      min_trust_level = Exemptions.min_trust_level
      return false if min_trust_level.nil?

      user.trust_level.to_i >= min_trust_level
    end

    def self.exempt_extension?(upload)
      extension = upload_extension(upload)
      extension.present? && Exemptions.extensions.include?(extension)
    end

    def self.in_scope?(upload)
      case SiteSetting.uploads_approval_review_scope.to_s
      when "images"
        image?(upload)
      when "attachments"
        !image?(upload)
      else
        true
      end
    end

    def self.image?(upload)
      extension = upload_extension(upload)
      extension.present? && IMAGE_EXTENSIONS.include?(extension)
    end

    def self.upload_extension(upload)
      File.extname(upload.original_filename.to_s).delete_prefix(".").downcase
    end

    module Exemptions
      module_function

      def usernames
        SiteSetting
          .uploads_approval_exempt_usernames
          .to_s
          .split(/[\s,;|]+/)
          .map(&:strip)
          .map(&:downcase)
          .reject(&:blank?)
          .uniq
      end

      def group_ids
        Array(SiteSetting.uploads_approval_exempt_groups_map).map(
          &:to_i
        ).reject(&:zero?)
      end

      def min_trust_level
        value = SiteSetting.uploads_approval_exempt_min_trust_level.to_s
        return nil if value.blank? || value == "none"

        value.to_i
      end

      def extensions
        SiteSetting
          .uploads_approval_exempt_extensions
          .to_s
          .split(/[\s,;]+/)
          .map { |extension| extension.delete_prefix(".").downcase }
          .reject(&:blank?)
          .uniq
      end
    end
  end
end
