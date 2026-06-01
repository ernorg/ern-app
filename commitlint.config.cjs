"use strict";

module.exports = {
  extends: ["@commitlint/config-conventional"],
  rules: {
    "scope-empty": [2, "never"],
    "scope-enum": [
      2,
      "always",
      [
        "tools-web",
        "tools-api",
        "ernesto-bot",
        "cms",
        "marketing",
        "platform",
        "ui",
        "shared",
        "deps",
        "config",
        "docs",
      ],
    ],
    "header-max-length": [2, "always", 100],
  },
};
