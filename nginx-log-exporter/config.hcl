# 앱 서버 nginx가 syslog(UDP)로 보내는 접근 로그 한 줄씩을 받아 응답 수를 센다.
# 앱 서버가 아니라 ops 박스에서 도는 이유: 앱 서버는 블루그린 배포에 쓸 메모리가 600MiB 경계에 붙어 있다.
#
# 앱 서버 nginx 쪽 설정(레포 밖, /etc/nginx/nginx.conf http 블록):
#   log_format metrics '$status $upstream_header_time "$request"';
#   access_log syslog:server=172.26.14.83:5531,tag=nginx,severity=info metrics;
# 기존 파일 로그(/var/log/nginx/access.log)는 그대로 둔다.
#
# answered_by: 누가 응답했나.
#   app   — 앱이 응답 머리를 보냈다($upstream_header_time이 숫자). 앱 메트릭에도 잡힌다.
#   nginx — 앱에서 응답을 못 받고 nginx가 직접 답했다("-"). 요청 제한 503, 앱이 꺼진 동안의 502, 시간 초과 504.
#           앱 메트릭에는 절대 안 잡히는 쪽이다.
# nginx 1.18로 실측(2026-12-04): 앱이 돌려준 503은 숫자, 연결 거부 502·limit_req 503은 "-".
listen {
  port = 4040
}

namespace "nginx" {
  format = "$status $upstream_header_time \"$request\""
  source {
    syslog {
      listen_address = "udp://0.0.0.0:5531"
      format = "rfc3164"
      tags = ["nginx"]
    }
  }
  relabel "answered_by" {
    from = "upstream_header_time"
    match "^-.*$" {
      replacement = "nginx"
    }
    match "^[0-9].*$" {
      replacement = "app"
    }
  }
}
