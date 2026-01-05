<%@ page contentType="text/html; charset=UTF-8" pageEncoding="UTF-8" %>
<%@ page import="java.sql.*" %>
<%@ page import="java.util.*" %>
<%@ page import="javax.naming.*" %>
<%@ page import="javax.sql.*" %>

<%!
    // JS string escape for alert/location.href (prevents script break / reflected XSS)
    public static String escJs(String s) {
        if (s == null) return "";
        StringBuilder sb = new StringBuilder(s.length() + 16);
        for (int i = 0; i < s.length(); i++) {
            char c = s.charAt(i);
            switch (c) {
                case '\\': sb.append("\\\\"); break;
                case '\'': sb.append("\\'"); break;
                case '"': sb.append("\\\""); break;
                case '\r': sb.append("\\r"); break;
                case '\n': sb.append("\\n"); break;
                case '\t': sb.append("\\t"); break;
                case '\b': sb.append("\\b"); break;
                case '\f': sb.append("\\f"); break;
                case '<': sb.append("\\u003C"); break;
                case '>': sb.append("\\u003E"); break;
                case '&': sb.append("\\u0026"); break;
                default:
                    if (c < 0x20) sb.append(String.format("\\u%04X", (int)c));
                    else sb.append(c);
            }
        }
        return sb.toString();
    }
%>

<%
    request.setCharacterEncoding("UTF-8");

    Map<String, String> currentUser = (Map<String, String>) session.getAttribute("sks_current_user");

    String msg = null;
    String go = null;

    if (currentUser == null) {
        msg = "로그인 후 이용 가능합니다.";
        go = "../login/login.jsp";
    }

    String idx = request.getParameter("idx");
    String boardIdx = request.getParameter("boardIdx");
    String content = request.getParameter("content");

    if (msg == null && (idx == null || idx.trim().isEmpty() || boardIdx == null || boardIdx.trim().isEmpty())) {
        msg = "잘못된 접근입니다.";
        go = "boardList.jsp";
    }

    if (msg == null && (content == null || content.trim().isEmpty())) {
        msg = "댓글 내용을 입력하세요.";
        go = "boardView.jsp?idx=" + boardIdx;
    }

    if (msg == null) {
        DataSource ds = null;
        try {
            ds = (DataSource) new InitialContext().lookup("java:comp/env/jdbc/HospitalDB");
        } catch (Exception e) {
            e.printStackTrace();
        }

        if (ds == null) {
            msg = "서버 설정 오류가 발생했습니다.";
            go = "boardView.jsp?idx=" + boardIdx;
        } else {
            String currentUserId = currentUser.get("userId") != null ? currentUser.get("userId") : currentUser.get("id");
            try (Connection conn = ds.getConnection()) {

                // 작성자 확인
                String sel = "SELECT writer FROM board_comments WHERE idx = ?";
                String writer = "";
                try (PreparedStatement ps = conn.prepareStatement(sel)) {
                    ps.setString(1, idx);
                    try (ResultSet rs = ps.executeQuery()) {
                        if (rs.next()) writer = rs.getString(1);
                    }
                }

                if (writer == null || writer.isEmpty() || !writer.equals(currentUserId)) {
                    msg = "수정 권한이 없습니다.";
                    go = "boardView.jsp?idx=" + boardIdx;
                } else {
                    String sql = "UPDATE board_comments SET content = ?, is_updated = 1, update_date = NOW() WHERE idx = ?";
                    try (PreparedStatement pstmt = conn.prepareStatement(sql)) {
                        pstmt.setString(1, content);
                        pstmt.setString(2, idx);
                        pstmt.executeUpdate();
                    }
                    msg = "댓글이 수정되었습니다.";
                    go = "boardView.jsp?idx=" + boardIdx;
                }

            } catch (Exception e) {
                e.printStackTrace();
                msg = "댓글 수정 중 오류가 발생했습니다.";
                go = "boardView.jsp?idx=" + boardIdx;
            }
        }
    }
%>

<script>
    alert('<%= escJs(msg) %>');
    location.href = '<%= escJs(go) %>';
</script>

