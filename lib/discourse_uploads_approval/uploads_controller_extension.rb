# frozen_string_literal: true

module ::DiscourseUploadsApproval
  module UploadsControllerExtension
    def create_upload(*args, **kwargs)
      upload = super
      ::DiscourseUploadsApproval::Registrar.call(upload, source: kwargs[:type])
      upload
    end
  end
end
