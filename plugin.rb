# frozen_string_literal: true

# name: discourse-uploads-approval
# about: Independent review records and a staff review page for uploaded files without changing existing upload, post, or review-queue behaviour.
# version: 0.1.0
# authors: 徐晓伟
# url: https://cnb.cool/xuxiaowei.com.cn/discourse-uploads-approval
# required_version: 3.4.0

enabled_site_setting :uploads_approval_enabled

add_admin_route "uploads_approval.title",
                "discourse-uploads-approval",
                use_new_show_route: true

register_svg_icon "upload"
register_svg_icon "images"
register_svg_icon "file"
register_svg_icon "circle-check"
register_svg_icon "circle-xmark"

register_asset "stylesheets/admin/uploads-approval.scss", :admin

module ::DiscourseUploadsApproval
  PLUGIN_NAME = "discourse-uploads-approval"
end

require_relative "lib/discourse_uploads_approval/engine"

after_initialize do
  require_relative "app/models/discourse_uploads_approval/log"
  require_relative "app/models/discourse_uploads_approval/review"
  require_relative "lib/discourse_uploads_approval/classifier"
  require_relative "lib/discourse_uploads_approval/query"
  require_relative "lib/discourse_uploads_approval/history_scanner"
  require_relative "lib/discourse_uploads_approval/notifier"
  require_relative "lib/discourse_uploads_approval/registrar"
  require_relative "lib/discourse_uploads_approval/upload_extension"
  require_relative "lib/discourse_uploads_approval/uploads_controller_extension"
  require_relative "app/jobs/regular/discourse_uploads_approval/scan_history"

  reloadable_patch do
    ::Upload.include(::DiscourseUploadsApproval::UploadExtension)

    ::UploadsController.singleton_class.prepend(
      ::DiscourseUploadsApproval::UploadsControllerExtension
    )
  end
end
