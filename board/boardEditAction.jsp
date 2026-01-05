<%@ page contentType="text/html;charset=UTF-8" language="java" %>
<%@ page import="java.io.*" %>
<%@ page import="java.util.*" %>
<%@ page import="java.sql.*" %>
<%@ page import="javax.naming.*" %>
<%@ page import="javax.sql.*" %>
<%@ page import="com.oreilly.servlet.MultipartRequest" %>
<%@ page import="com.oreilly.servlet.multipart.DefaultFileRenamePolicy" %>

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
    String go = null;
    boolean goHistoryBack = false;
    boolean successRedirect = false;

    Map<String, String> currentUser = (Map<String, String>) session.getAttribute("sks_current_user");
    if (currentUser == null) {
        msg = "로그인 후 이용 가능합니다.";
        go = "../login/login.jsp";
    }

    DataSource ds = null;
    try {
        ds = (DataSource) new InitialContext().lookup("java:comp/env/jdbc/HospitalDB");
    } catch (Exception e) {
        getServletContext().log("[boardEditAction.jsp] JNDI error", e);
    }

    if (msg == null && ds == null) {
        msg = "서버 설정 오류가 발생했습니다.";
        go = "boardList.jsp";
    }

    String uploadDir = "/var/lib/tomcat9/uploads_data";
    new File(uploadDir).mkdirs();

    List<File> newlyCreatedFiles = new ArrayList<>();

    if (msg == null) {
        try {
            int maxSize = 10 * 1024 * 1024;
            String enc = "UTF-8";

            MultipartRequest multi = new MultipartRequest(
                    request, uploadDir, maxSize, enc, new DefaultFileRenamePolicy()
            );

            String idx = multi.getParameter("idx");
            String title = multi.getParameter("title");
            String content = multi.getParameter("content");
            int isNotice = (multi.getParameter("is_notice") != null) ? 1 : 0;
            int isSecret = (multi.getParameter("is_secret") != null) ? 1 : 0;

            if (idx == null || idx.trim().isEmpty()) {
                msg = "잘못된 접근입니다.";
                go = "boardList.jsp";
            } else if (title == null || title.trim().isEmpty()) {
                msg = "제목을 입력하세요.";
                goHistoryBack = true;
            } else if (content == null || content.trim().isEmpty()) {
                msg = "내용을 입력하세요.";
                goHistoryBack = true;
            } else {

                // deleteFileIdx[] (기존 첨부 삭제)
                String[] deleteFileIdxArr = multi.getParameterValues("deleteFileIdx");

                // 신규 파일 수집
                Enumeration<?> files = multi.getFileNames();
                List<Map<String, Object>> acceptedFiles = new ArrayList<>();

                Set<String> allowExt = new HashSet<>(Arrays.asList(
                        "txt","pdf","png","jpg","jpeg","gif","zip","hwp","doc","docx","ppt","pptx","xls","xlsx"
                ));

                while (files.hasMoreElements()) {
                    String inputName = String.valueOf(files.nextElement());
                    String storedName = multi.getFilesystemName(inputName);
                    String oriName = multi.getOriginalFileName(inputName);
                    File f = multi.getFile(inputName);
                    if (storedName == null || oriName == null || f == null) continue;

                    String ext = "";
                    int dot = oriName.lastIndexOf('.');
                    if (dot >= 0 && dot < oriName.length()-1) ext = oriName.substring(dot+1).toLowerCase();
                    if (!allowExt.contains(ext)) {
                        try { if (f.exists()) f.delete(); } catch(Exception ignore) {}
                        msg = "허용되지 않는 파일 형식입니다: " + oriName;
                        goHistoryBack = true;
                        break;
                    }

                    newlyCreatedFiles.add(f);

                    Map<String, Object> fm = new HashMap<>();
                    fm.put("stored", storedName);
                    fm.put("ori", oriName);
                    fm.put("size", f.length());
                    acceptedFiles.add(fm);
                }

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
                                msg = "수정 권한이 없습니다.";
                                goHistoryBack = true;
                            } else {
                                // 게시글 update
                                String upSql =
                                        "UPDATE board SET title=?, content=?, is_notice=?, is_secret=?, is_updated=1, update_date=NOW() WHERE idx=?";
                                try (PreparedStatement ps = conn.prepareStatement(upSql)) {
                                    ps.setString(1, title);
                                    ps.setString(2, content);
                                    ps.setInt(3, isNotice);
                                    ps.setInt(4, isSecret);
                                    ps.setString(5, idx);
                                    ps.executeUpdate();
                                }

                                // 기존 파일 삭제(체크된 idx)
                                if (deleteFileIdxArr != null && deleteFileIdxArr.length > 0) {
                                    // 파일명 조회 후 DB 삭제 + 실제 파일 삭제
                                    String sel = "SELECT file_name FROM board_files WHERE idx = ?";
                                    String del = "DELETE FROM board_files WHERE idx = ?";

                                    for (String fidx : deleteFileIdxArr) {
                                        String stored = null;
                                        try (PreparedStatement ps = conn.prepareStatement(sel)) {
                                            ps.setString(1, fidx);
                                            try (ResultSet rs = ps.executeQuery()) {
                                                if (rs.next()) stored = rs.getString(1);
                                            }
                                        }

                                        try (PreparedStatement ps = conn.prepareStatement(del)) {
                                            ps.setString(1, fidx);
                                            ps.executeUpdate();
                                        }

                                        if (stored != null && !stored.isEmpty()) {
                                            File real = new File(uploadDir, stored);
                                            try { if (real.exists()) real.delete(); } catch(Exception ignore) {}
                                        }
                                    }
                                }

                                // 신규 파일 insert
                                if (!acceptedFiles.isEmpty()) {
                                    String fileSql =
                                            "INSERT INTO board_files (board_idx, file_name, file_ori_name, file_size) VALUES (?, ?, ?, ?)";
                                    try (PreparedStatement ps = conn.prepareStatement(fileSql)) {
                                        for (Map<String, Object> fm : acceptedFiles) {
                                            ps.setInt(1, Integer.parseInt(idx));
                                            ps.setString(2, String.valueOf(fm.get("stored")));
                                            ps.setString(3, String.valueOf(fm.get("ori")));
                                            ps.setLong(4, ((Long) fm.get("size")).longValue());
                                            ps.executeUpdate();
                                        }
                                    }
                                }

                                conn.commit();
                                response.sendRedirect("boardView.jsp?idx=" + idx);
                                successRedirect = true;
                            }

                        } catch (Exception e) {
                            conn.rollback();
                            throw e;
                        } finally {
                            conn.setAutoCommit(true);
                        }
                    }
                }

                if (msg != null) {
                    for (File f : newlyCreatedFiles) {
                        try { if (f != null && f.exists()) f.delete(); } catch(Exception ignore) {}
                    }
                }
            }

        } catch (Exception e) {
            getServletContext().log("[boardEditAction.jsp] error", e);
            for (File f : newlyCreatedFiles) {
                try { if (f != null && f.exists()) f.delete(); } catch(Exception ignore) {}
            }
            msg = "처리 중 오류가 발생했습니다.";
            goHistoryBack = true;
        }
    }

    if (successRedirect) return;

    if (go == null) go = "boardList.jsp";
%>

<script>
    alert('<%= escJs(msg == null ? "처리가 완료되었습니다." : msg) %>');
    <% if (goHistoryBack) { %>
        history.back();
    <% } else { %>
        location.href = '<%= escJs(go) %>';
    <% } %>
</script>

