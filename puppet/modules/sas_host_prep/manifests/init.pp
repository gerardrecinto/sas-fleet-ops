# Same desired state as ansible/roles/sas_host_prep, in Puppet. scripts/parity.sh compares the two.
class sas_host_prep (
  String  $sas_user   = 'sas',
  String  $sas_group  = 'sas',
  Integer $sas_uid    = 1100,
  Integer $sas_gid    = 1100,
  String  $home       = '/opt/sas',
  String  $data_dir   = '/sasdata',
  String  $work_dir   = '/saswork',
  String  $dir_mode   = '0750',
  Integer $nofile     = 32768,
  Integer $nproc      = 65536,
) {
  group { $sas_group:
    ensure => present,
    gid    => $sas_gid,
  }

  user { $sas_user:
    ensure     => present,
    uid        => $sas_uid,
    gid        => $sas_group,
    home       => $home,
    managehome => false,
    shell      => '/bin/bash',
    require    => Group[$sas_group],
  }

  file { [$home, $data_dir, $work_dir]:
    ensure  => directory,
    owner   => $sas_user,
    group   => $sas_group,
    mode    => $dir_mode,
    require => User[$sas_user],
  }

  file { '/etc/security/limits.d/90-sas.conf':
    ensure  => file,
    owner   => 'root',
    group   => 'root',
    mode    => '0644',
    content => "# Managed by Puppet (sas_host_prep)\n${sas_user} soft nofile ${nofile}\n${sas_user} hard nofile ${nofile}\n${sas_user} soft nproc ${nproc}\n${sas_user} hard nproc ${nproc}\n",
  }
}
