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
        msg = "로그인 후 댓글 작성이 가능합니다.";
        go = "../login/login.jsp";
    }

    String boardIdx = request.getParameter("boardIdx");
    String content = request.getParameter("content");

    if (msg == null && (boardIdx == null || boardIdx.trim().isEmpty())) {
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
            String writer = currentUser.get("userId") != null ? currentUser.get("userId") : currentUser.get("id");
            String writerName = currentUser.get("name");

            try (Connection conn = ds.getConnection()) {
                String sql = "INSERT INTO board_comments (board_idx, writer, writer_name, content, reg_date, is_updated) VALUES (?, ?, ?, ?, NOW(), 0)";
                try (PreparedStatement pstmt = conn.prepareStatement(sql)) {
                    pstmt.setString(1, boardIdx);
                    pstmt.setString(2, writer);
                    pstmt.setString(3, writerName);
                    pstmt.setString(4, content);
                    pstmt.executeUpdate();
                }
                msg = "댓글이 등록되었습니다.";
                go = "boardView.jsp?idx=" + boardIdx;

            } catch (Exception e) {
                e.printStackTrace();
                msg = "댓글 등록 중 오류가 발생했습니다.";
                go = "boardView.jsp?idx=" + boardIdx;
            }
        }
    }
%>

<script>
    alert('<%= escJs(msg) %>');
    location.href = '<%= escJs(go) %>';
</script>

