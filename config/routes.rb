# frozen_string_literal: true

DiscourseUploadsApproval::Engine.routes.draw do
  get "/uploads" => "admin#index"
  get "/uploads/:upload_id/logs" => "admin#logs"
  post "/uploads/:upload_id/approve" => "admin#approve"
  post "/uploads/:upload_id/reject" => "admin#reject"
  post "/uploads/:upload_id/reopen" => "admin#reopen"
  delete "/uploads/:upload_id/file" => "admin#destroy_file"

  get "/scan/preview" => "admin#scan_preview"
  get "/scan" => "admin#scan_status"
  post "/scan" => "admin#scan"
end

Discourse::Application.routes.draw do
  scope "/admin/plugins/discourse-uploads-approval",
        constraints: AdminConstraint.new do
    get "/uploads(/*path)" => "discourse_uploads_approval/admin#page"
  end

  mount ::DiscourseUploadsApproval::Engine,
        at: "/admin/plugins/discourse-uploads-approval/api"
end
