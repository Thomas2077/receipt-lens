const fs = require('fs');
const path = require('path');
const { IOSConfig, withXcodeProject } = require('expo/config-plugins');

/** App Intent 要编进主 App 目标，快捷指令里才能看到。 */
module.exports = (config) =>
  withXcodeProject(config, (cfg) => {
    const { platformProjectRoot, projectName } = cfg.modRequest;
    fs.copyFileSync(path.join(__dirname, 'ShotIntent.swift'), path.join(platformProjectRoot, projectName, 'ShotIntent.swift'));
    const filepath = `${projectName}/ShotIntent.swift`;
    if (!cfg.modResults.hasFile(filepath)) {
      IOSConfig.XcodeUtils.addBuildSourceFileToGroup({ filepath, groupName: projectName, project: cfg.modResults });
    }
    return cfg;
  });
