{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.bespoke.selinux;

  escapeRegex = builtins.replaceStrings
    [ "\\" "." "+" "*" "?" "(" ")" "[" "]" "{" "}" "|" "^" "$" ]
    [ "\\\\" "\\." "\\+" "\\*" "\\?" "\\(" "\\)" "\\[" "\\]" "\\{" "\\}" "\\|" "\\^" "\\$" ];

  extraTypeDecls = lib.concatMapStringsSep "\n" (t: "type ${t};") cfg.extraTypes;
  extraRuleLines = lib.concatStringsSep "\n" cfg.extraRules;

  serviceFileContexts = lib.filter (line: line != "") [
    "${escapeRegex "${config.systemd.package}/lib/systemd/systemd"} system_u:object_r:systemd_exec_t:s0"
    (lib.optionalString config.services.openssh.enable
      "${escapeRegex "${pkgs.openssh}/bin/sshd"} system_u:object_r:sshd_exec_t:s0"
    )
    (lib.optionalString config.services.lighttpd.enable
      "${escapeRegex "${pkgs.lighttpd}/bin/lighttpd"} system_u:object_r:httpd_exec_t:s0"
    )
  ];

  policyConf = pkgs.writeText "bespokeos-policy.conf" ''
    # 1. Object class declarations
    class security
    class process
    class system
    class capability
    class filesystem
    class file
    class dir
    class fd
    class lnk_file
    class chr_file
    class blk_file
    class sock_file
    class fifo_file

    # 2. Initial SIDs in kernel order
    sid kernel
    sid security
    sid unlabeled
    sid fs
    sid file
    sid file_labels
    sid init
    sid any_socket
    sid port
    sid netif
    sid netmsg
    sid node
    sid igmp_packet
    sid icmp_socket
    sid tcp_socket
    sid sysctl_modprobe
    sid sysctl
    sid sysctl_fs
    sid sysctl_kernel
    sid sysctl_net
    sid sysctl_net_unix
    sid sysctl_vm
    sid sysctl_dev
    sid kmod
    sid policy
    sid scmp_packet
    sid devnull

    # 3. Access vectors
    class security { compute_av compute_create compute_member check_context load_policy compute_relabel compute_user setenforce setbool setsecparam setcheckreqprot read_policy validate_trans }
    class process { fork transition sigchld sigkill sigstop signull signal ptrace getsched setsched getsession getpgid setpgid getcap setcap share getattr setexec setfscreate noatsecure siginh setrlimit rlimitinh dyntransition setcurrent execmem execstack execheap setkeycreate setsockcreate getrlimit }
    class system { ipc_info syslog_read syslog_mod syslog_console module_request module_load halt reboot status start stop enable disable reload }
    class capability { chown dac_override dac_read_search fowner fsetid kill setgid setuid setpcap linux_immutable net_bind_service net_broadcast net_admin net_raw ipc_lock ipc_owner sys_module sys_rawio sys_chroot sys_ptrace sys_pacct sys_admin sys_boot sys_nice sys_resource sys_time sys_tty_config mknod lease audit_write audit_control setfcap }
    class filesystem { mount remount unmount getattr relabelfrom relabelto associate quotamod quotaget watch }
    class file { ioctl read write create getattr setattr lock relabelfrom relabelto append map unlink link rename execute quotaon mounton audit_access open execmod watch watch_mount watch_sb watch_with_perm watch_reads entrypoint }
    class dir { ioctl read write create getattr setattr lock relabelfrom relabelto append map unlink link rename execute quotaon mounton audit_access open watch watch_mount watch_sb watch_with_perm watch_reads add_name remove_name reparent search rmdir }
    class fd { use }
    class lnk_file { ioctl read write create getattr setattr lock relabelfrom relabelto append map unlink link rename execute quotaon mounton audit_access open watch watch_mount watch_sb watch_with_perm watch_reads }
    class chr_file { ioctl read write create getattr setattr lock relabelfrom relabelto append map unlink link rename execute quotaon mounton audit_access open watch watch_mount watch_sb watch_with_perm watch_reads }
    class blk_file { ioctl read write create getattr setattr lock relabelfrom relabelto append map unlink link rename execute quotaon mounton audit_access open watch watch_mount watch_sb watch_with_perm watch_reads }
    class sock_file { ioctl read write create getattr setattr lock relabelfrom relabelto append map unlink link rename execute quotaon mounton audit_access open watch watch_mount watch_sb watch_with_perm watch_reads }
    class fifo_file { ioctl read write create getattr setattr lock relabelfrom relabelto append map unlink link rename execute quotaon mounton audit_access open watch watch_mount watch_sb watch_with_perm watch_reads }

    # 4. MLS definitions
    sensitivity s0;
    dominance { s0 }
    category c0;
    level s0:c0;
    mlsconstrain file { read } (h1 dom l2);

    # 5. Types, attributes, roles, and baseline rules
    attribute domain;
    attribute file_type;

    type kernel_t, domain;
    type init_t, domain;
    type unconfined_t, domain;

    type unlabeled_t, file_type;
    type fs_t, file_type;
    type root_t, file_type;
    type etc_t, file_type;
    type var_t, file_type;
    type tmp_t, file_type;
    type boot_t, file_type;
    type nix_store_t, file_type;
    type nix_bin_t, file_type;
    type systemd_exec_t, file_type;
    type sshd_exec_t, file_type;
    type httpd_exec_t, file_type;
    type proc_t, file_type;
    type sysfs_t, file_type;
    type selinuxfs_t, file_type;
    type devtmpfs_t, file_type;
    type tmpfs_t, file_type;
    type cgroup_t, file_type;
    type vfat_t, file_type;
    type efivarfs_t, file_type;
    ${extraTypeDecls}

    role system_r;
    role system_r types domain;

    allow domain domain:process *;
    allow domain domain:fd use;
    allow domain domain:fifo_file *;
    allow domain domain:sock_file *;
    allow domain domain:lnk_file *;
    allow domain domain:file *;
    allow domain domain:dir *;
    allow domain self:capability *;
    allow domain kernel_t:system *;
    allow domain kernel_t:security *;
    allow domain file_type:filesystem *;
    allow domain file_type:file *;
    allow domain file_type:dir *;
    allow domain file_type:lnk_file *;
    allow domain file_type:chr_file *;
    allow domain file_type:blk_file *;
    allow domain file_type:sock_file *;
    allow domain file_type:fifo_file *;
    allow file_type file_type:filesystem associate;
    ${extraRuleLines}

    # 6. Users
    user system_u roles { system_r } level s0 range s0 - s0:c0;

    # 7. Initial SID context bindings
    sid kernel system_u:system_r:kernel_t:s0
    sid security system_u:object_r:selinuxfs_t:s0
    sid unlabeled system_u:object_r:unlabeled_t:s0
    sid fs system_u:object_r:fs_t:s0
    sid file system_u:object_r:unlabeled_t:s0
    sid file_labels system_u:object_r:unlabeled_t:s0
    sid init system_u:system_r:init_t:s0
    sid any_socket system_u:object_r:unlabeled_t:s0
    sid port system_u:object_r:unlabeled_t:s0
    sid netif system_u:object_r:unlabeled_t:s0
    sid netmsg system_u:object_r:unlabeled_t:s0
    sid node system_u:object_r:unlabeled_t:s0
    sid igmp_packet system_u:object_r:unlabeled_t:s0
    sid icmp_socket system_u:object_r:unlabeled_t:s0
    sid tcp_socket system_u:object_r:unlabeled_t:s0
    sid sysctl_modprobe system_u:object_r:unlabeled_t:s0
    sid sysctl system_u:object_r:unlabeled_t:s0
    sid sysctl_fs system_u:object_r:unlabeled_t:s0
    sid sysctl_kernel system_u:object_r:unlabeled_t:s0
    sid sysctl_net system_u:object_r:unlabeled_t:s0
    sid sysctl_net_unix system_u:object_r:unlabeled_t:s0
    sid sysctl_vm system_u:object_r:unlabeled_t:s0
    sid sysctl_dev system_u:object_r:unlabeled_t:s0
    sid kmod system_u:object_r:unlabeled_t:s0
    sid policy system_u:object_r:unlabeled_t:s0
    sid scmp_packet system_u:object_r:unlabeled_t:s0
    sid devnull system_u:object_r:devtmpfs_t:s0

    # 8. Filesystem labeling behaviors
    fs_use_xattr erofs system_u:object_r:fs_t:s0;
    fs_use_xattr xfs system_u:object_r:fs_t:s0;
    fs_use_xattr ext4 system_u:object_r:fs_t:s0;
    fs_use_xattr btrfs system_u:object_r:fs_t:s0;
    fs_use_xattr zfs system_u:object_r:fs_t:s0;
    fs_use_xattr overlay system_u:object_r:fs_t:s0;
    fs_use_task pipefs system_u:object_r:fs_t:s0;
    fs_use_task sockfs system_u:object_r:fs_t:s0;
    fs_use_trans devpts system_u:object_r:devtmpfs_t:s0;
    fs_use_trans devtmpfs system_u:object_r:devtmpfs_t:s0;
    fs_use_trans tmpfs system_u:object_r:tmpfs_t:s0;
    fs_use_trans shm system_u:object_r:tmpfs_t:s0;

    # 9. Pseudo-filesystem contexts
    genfscon proc / system_u:object_r:proc_t:s0
    genfscon sysfs / system_u:object_r:sysfs_t:s0
    genfscon selinuxfs / system_u:object_r:selinuxfs_t:s0
    genfscon cgroup / system_u:object_r:cgroup_t:s0
    genfscon cgroup2 / system_u:object_r:cgroup_t:s0
    genfscon vfat / system_u:object_r:vfat_t:s0
    genfscon efivarfs / system_u:object_r:efivarfs_t:s0
    genfscon securityfs / system_u:object_r:sysfs_t:s0
    genfscon debugfs / system_u:object_r:sysfs_t:s0
    genfscon tracefs / system_u:object_r:sysfs_t:s0
    genfscon pstore / system_u:object_r:sysfs_t:s0
    genfscon bpf / system_u:object_r:sysfs_t:s0
    genfscon configfs / system_u:object_r:sysfs_t:s0
    genfscon ramfs / system_u:object_r:tmpfs_t:s0
    genfscon rootfs / system_u:object_r:root_t:s0
  '';

  fileContextsText = lib.concatStringsSep "\n" (
    lib.filter (line: line != "") (
      [
        "/ system_u:object_r:root_t:s0"
        "/etc(/.*)? system_u:object_r:etc_t:s0"
        "/var(/.*)? system_u:object_r:var_t:s0"
        "/boot(/.*)? system_u:object_r:boot_t:s0"
        "/tmp(/.*)? system_u:object_r:tmp_t:s0"
        "/root(/.*)? system_u:object_r:root_t:s0"
        "/home(/.*)? system_u:object_r:root_t:s0"
        "/nix/store(/.*)? system_u:object_r:nix_store_t:s0"
        "/nix/store/[^/]+/bin(/.*)? system_u:object_r:nix_bin_t:s0"
      ]
      ++ serviceFileContexts
      ++ cfg.extraFileContexts
    )
  );

  fileContextsFile = pkgs.writeText "bespokeos-file-contexts" (fileContextsText + "\n");

  selinuxPolicy =
    pkgs.runCommand "selinux-policy-${cfg.policyName}"
      {
        nativeBuildInputs = [
          pkgs.buildPackages.checkpolicy
          pkgs.buildPackages.libselinux.bin
        ];
      }
      ''
        mkdir -p $out/policy $out/contexts/files

        checkpolicy -M -U allow -c 33 -o $out/policy/policy.33 ${policyConf}

        cp ${fileContextsFile} $out/contexts/files/file_contexts
        if command -v sefcontext_compile >/dev/null 2>&1; then
          sefcontext_compile $out/contexts/files/file_contexts
        fi

        cat > $out/contexts/default_contexts <<'EOF'
        system_r:init_t:s0 system_r:unconfined_t:s0
        system_r:unconfined_t:s0 system_r:unconfined_t:s0
        EOF

        cat > $out/contexts/default_type <<'EOF'
        system_r:unconfined_t
        EOF

        cat > $out/contexts/failsafe_context <<'EOF'
        system_r:unconfined_t:s0
        EOF

        cat > $out/contexts/initrc_context <<'EOF'
        system_u:system_r:init_t:s0
        EOF

        cat > $out/contexts/removable_context <<'EOF'
        system_u:object_r:unlabeled_t:s0
        EOF

        : > $out/contexts/customizable_types
      '';
in
{
  options.bespoke.selinux = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Enable modular SELinux policy, kernel support, and offline EROFS labeling.";
    };

    mode = lib.mkOption {
      type = lib.types.enum [
        "permissive"
        "enforcing"
      ];
      default = "permissive";
      description = "SELinux runtime enforcement mode.";
    };

    policyName = lib.mkOption {
      type = lib.types.str;
      default = "bespokeos";
      description = "Name of the SELinux policy under /etc/selinux.";
    };

    extraTypes = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "Additional SELinux type declarations appended to policy.conf.";
    };

    extraRules = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "Additional SELinux type enforcement rules appended to policy.conf.";
    };

    extraFileContexts = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "Additional file_contexts entries appended after the default rules.";
    };
  };

  config = lib.mkIf cfg.enable {
    nixpkgs.overlays = [
      (_final: prev: {
        erofs-utils = prev.erofs-utils.overrideAttrs (old: {
          buildInputs =
            (old.buildInputs or [ ])
            ++ lib.optionals (!lib.elem prev.libselinux (old.buildInputs or [ ])) [ prev.libselinux ];
          configureFlags =
            (lib.filter (f: f != "--without-selinux") (old.configureFlags or [ ]))
            ++ lib.optionals (!lib.elem "--with-selinux" (old.configureFlags or [ ])) [
              "--with-selinux"
            ];
        });
      })
    ];

    boot.kernelPatches = [
      {
        name = "selinux-config";
        patch = null;
        structuredExtraConfig = {
          SECURITY_SELINUX = lib.kernel.yes;
          SECURITY_SELINUX_DEVELOP = lib.kernel.yes;
          SECURITY_SELINUX_AVC_STATS = lib.kernel.yes;
          SECURITY_NETWORK = lib.kernel.yes;
          AUDIT = lib.kernel.yes;
        };
      }
    ];

    boot.kernelParams = [
      "lsm=landlock,lockdown,yama,integrity,bpf,selinux"
      "enforcing=${if cfg.mode == "enforcing" then "1" else "0"}"
    ];

    systemd.package = pkgs.systemd.override { withSelinux = true; };

    environment.systemPackages = [
      pkgs.libselinux
      pkgs.libselinux.bin
      pkgs.policycoreutils
    ];

    environment.etc."selinux/config".text = ''
      SELINUX=${cfg.mode}
      SELINUXTYPE=${cfg.policyName}
    '';

    environment.etc."selinux/${cfg.policyName}".source = selinuxPolicy;

    image.repart.mkfsOptions.erofs = [
      "--mount-point=/nix/store"
      "--file-contexts=${selinuxPolicy}/contexts/files/file_contexts"
    ];

    systemd.services.selinux-relabel-root = {
      description = "Relabel mutable root directories for SELinux";
      wantedBy = [ "multi-user.target" ];
      after = [ "local-fs.target" ];
      before = [ "multi-user.target" ];
      unitConfig.ConditionSecurity = "selinux";
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
      };
      path = [ pkgs.policycoreutils ];
      script = ''
        restorecon -RF /var /etc /root /home /tmp || true
      '';
    };
  };
}
