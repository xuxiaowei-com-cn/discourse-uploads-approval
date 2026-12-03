import { ajax } from "discourse/lib/ajax";
import DiscourseRoute from "discourse/routes/discourse";
import { i18n } from "discourse-i18n";

const API = "/admin/plugins/discourse-uploads-approval/api";

export default class AdminPluginsShowDiscourseUploadsApprovalRoute extends DiscourseRoute {
  model() {
    return ajax(`${API}/uploads.json`);
  }

  setupController(controller, model) {
    super.setupController(controller, model);
    controller.setup(model);
  }

  titleToken() {
    return i18n("uploads_approval.admin.title");
  }
}
