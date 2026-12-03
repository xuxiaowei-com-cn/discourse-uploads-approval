import Component from "@glimmer/component";
import { modifier } from "ember-modifier";
import applyLightbox from "discourse/lib/lightbox";

export default class UploadsApprovalPreview extends Component {
  lightbox = modifier((element) => {
    if (element.querySelector(".lightbox")) {
      applyLightbox(element);
    }
  });

  <template>
    <div class="uploads-approval__preview" {{this.lightbox}}>
      <a
        class="lightbox uploads-approval__preview-link"
        href={{@upload.url}}
        title={{@upload.original_filename}}
      >
        <img
          class="uploads-approval__thumb"
          src={{@upload.url}}
          alt={{@upload.original_filename}}
          loading="lazy"
        />
      </a>
    </div>
  </template>
}
