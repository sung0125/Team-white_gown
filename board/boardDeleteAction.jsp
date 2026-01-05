<%@ page contentType="text/html;charset=UTF-8" language="java" %>
<%@ page import="java.sql.*" %>
<%@ page import="java.io.*" %>
<%@ page import="java.util.*" %>
<%@ page import="javax.naming.*" %>
<%@ page import="javax.sql.*" %>

<%!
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

    String msg = null;
    String go = "boardList.jsp";
    boolean goHistoryBack = false;

    Map<String, String> currentUser = (Map<String, String>) session.getAttribute("sks_current_user");
    if (currentUser == null) {
        msg = "로그인 후 이용 가능합니다.";
        go = "../login/login.jsp";
    }

    String idx = request.getParameter("idx");
    if (msg == null && (idx == null || idx.trim().isEmpty())) {
        msg = "잘못된 접근입니다.";
        go = "boardList.jsp";
    }

    DataSource ds = null;
    try {
        ds = (DataSource) new InitialContext().lookup("java:comp/env/jdbc/HospitalDB");
    } catch (Exception e) { getServletContext().log("[boardDeleteAction.jsp] JNDI error", e); }

    if (msg == null && ds == null) {
        msg = "서버 설정 오류가 발생했습니다.";
        go = "boardList.jsp";
    }

    String uploadDir = "/var/lib/tomcat9/uploads_data";

    if (msg == null) {
        try (Connection conn = ds.getConnection()) {
            conn.setAutoCommit(false);

            try {
                // 권한 체크(작성자/관리자)
                String writerSql = "SELECT writer FROM board WHERE idx = ?";
                String writerId = "";
                try (PreparedStatement ps = conn.prepareStatement(writerSql)) {
                    ps.setString(1, idx);
                    try (ResultSet rs = ps.executeQuery()) {
                        if (rs.next()) writerId = rs.getString(1);
                    }
                }

                String currentUserId = currentUser.get("userId") != null ? currentUser.get("userId") : currentUser.get("id");
                String currentUserRole = currentUser.get("role");
                boolean isAdmin = "ADMIN".equals(currentUserRole);

                if (writerId == null || writerId.isEmpty() || (!writerId.equals(currentUserId) && !isAdmin)) {
                    msg = "삭제 권한이 없습니다.";
                    goHistoryBack = true;
                } else {

                    // 첨부파일 조회 후 삭제
                    List<String> storedFiles = new ArrayList<>();
                    String fsel = "SELECT file_name FROM board_files WHERE board_idx = ?";
                    try (PreparedStatement ps = conn.prepareStatement(fsel)) {
                        ps.setString(1, idx);
                        try (ResultSet rs = ps.executeQuery()) {
                            while (rs.next()) storedFiles.add(rs.getString(1));
                        }
                    }

                    // DB 삭제 순서: files/comments/board
                    try (PreparedStatement ps = conn.prepareStatement("DELETE FROM board_files WHERE board_idx = ?")) {
                        ps.setString(1, idx);
                        ps.executeUpdate();
                    }
                    try (PreparedStatement ps = conn.prepareStatement("DELETE FROM board_comments WHERE board_idx = ?")) {
                        ps.setString(1, idx);
                        ps.executeUpdate();
                    }
                    try (PreparedStatement ps = conn.prepareStatement("DELETE FROM board WHERE idx = ?")) {
                        ps.setString(1, idx);
                        ps.executeUpdate();
                    }

                    conn.commit();

                    // 실제 파일 삭제
                    for (String stored : storedFiles) {
                        if (stored == null || stored.isEmpty()) continue;
                        File f = new File(uploadDir, stored);
                        try { if (f.exists()) f.delete(); } catch(Exception ignore) {}
                    }

                    msg = "삭제되었습니다.";
                    go = "boardList.jsp";
                }

            } catch (Exception e) {
                conn.rollback();
                throw e;
            } finally {
                conn.setAutoCommit(true);
            }

        } catch (Exception e) {
            getServletContext().log("[boardDeleteAction.jsp] error", e);
            msg = "처리 중 오류가 발생했습니다.";
            goHistoryBack = true;
        }
    }
%>

<script>
    alert('<%= escJs(msg == null ? "처리가 완료되었습니다." : msg) %>');
    <% if (goHistoryBack) { %>
        history.back();
    <% } else { %>
        location.href = '<%= escJs(go) %>';
    <% } %>
</script>

