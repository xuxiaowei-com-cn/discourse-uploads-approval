export default {
  resource: "admin.adminPlugins.show",

  path: "/plugins",

  map() {
    this.route("discourse-uploads-approval", { path: "uploads" });
  },
};
