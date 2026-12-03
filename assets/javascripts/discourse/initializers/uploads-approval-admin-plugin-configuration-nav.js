import { withPluginApi } from "discourse/lib/plugin-api";

export default {
  name: "uploads-approval-admin-plugin-configuration-nav",

  initialize(container) {
    const currentUser = container.lookup("service:current-user");
    if (!currentUser?.admin) {
      return;
    }

    withPluginApi((api) => {
      api.setAdminPluginIcon("discourse-uploads-approval", "upload");
      api.addAdminPluginConfigurationNav("discourse-uploads-approval", [
        {
          label: "uploads_approval.admin.nav_title",
          route: "adminPlugins.show.discourse-uploads-approval",
          description: "uploads_approval.admin.nav_description",
        },
      ]);
    });
  },
};
