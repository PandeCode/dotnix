# serviceConfig for a service that listens on /run/<name>/<name>.sock, for
# caddy only. the socket comes out as the service's user with its group,
# so root hands the folder and the socket to caddy's group once it is there
{
  lib,
  pkgs,
  group,
}:

name:

let
  dir = "/run/${name}";
  # ttyd takes it for a socket only with this ending
  socket = "${dir}/${name}.sock";
in

{
  inherit socket;

  serviceConfig = {
    # systemd makes the folder fresh on every start and drops it on stop,
    # so an old socket can't be left behind for the server to trip on
    RuntimeDirectory = name;
    RuntimeDirectoryMode = "0750";
    ExecStartPre = "${lib.meta.getExe' pkgs.coreutils "rm"} -f ${socket}";
    ExecStartPost = "+${pkgs.writeShellScript "${name}-socket" ''
      while [ ! -S ${socket} ]; do sleep 0.2; done
      chgrp ${group} ${dir} ${socket}
      chmod 0660 ${socket}
    ''}";
  };
}
