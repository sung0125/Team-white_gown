<%@ page contentType="text/html;charset=UTF-8" language="java" %>
<%@ page import="java.io.*" %>
<%@ page import="java.util.*" %>
<%@ page import="java.sql.*" %>
<%@ page import="javax.naming.*" %>
<%@ page import="javax.sql.*" %>
<%@ page import="com.oreilly.servlet.MultipartRequest" %>
<%@ page import="com.oreilly.servlet.multipart.DefaultFileRenamePolicy" %>

<%!
    // ===== JS escape (alert/location) =====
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

    // 로그인 체크
    Map<String, String> currentUser = (Map<String, String>) session.getAttribute("sks_current_user");
    if (currentUser == null) {
        msg = "로그인 후 이용 가능합니다.";
        go = "../login/login.jsp";
    }

    DataSource ds = null;
    try {
        ds = (DataSource) new InitialContext().lookup("java:comp/env/jdbc/HospitalDB");
    } catch (Exception e) {
        getServletContext().log("[boardWriteAction.jsp] JNDI error", e);
    }

    if (msg == null && ds == null) {
        msg = "서버 설정 오류가 발생했습니다.";
        go = "boardList.jsp";
    }

    // 업로드 저장 경로
    String uploadDir = "/var/lib/tomcat9/uploads_data";
    new File(uploadDir).mkdirs();

    // 업로드 처리 중 생성된 파일 추적(실패 시 정리)
    List<File> newlyCreatedFiles = new ArrayList<>();

    if (msg == null) {
        try {
            int maxSize = 10 * 1024 * 1024; // 10MB
            String enc = "UTF-8";

            MultipartRequest multi = new MultipartRequest(
                    request,
                    uploadDir,
                    maxSize,
                    enc,
                    new DefaultFileRenamePolicy()
            );

            String title = multi.getParameter("title");
            String content = multi.getParameter("content");
            int isNotice = (multi.getParameter("is_notice") != null) ? 1 : 0;
            int isSecret = (multi.getParameter("is_secret") != null) ? 1 : 0;

            if (title == null || title.trim().isEmpty()) {
                msg = "제목을 입력하세요.";
                goHistoryBack = true;
            } else if (content == null || content.trim().isEmpty()) {
                msg = "내용을 입력하세요.";
                goHistoryBack = true;
            } else {

                // 사용자 식별
                String writer = currentUser.get("userId") != null ? currentUser.get("userId") : currentUser.get("id");
                String writerName = currentUser.get("name");

                // ===== 파일 목록 수집/검증 =====
                Enumeration<?> files = multi.getFileNames();
                List<Map<String, Object>> acceptedFiles = new ArrayList<>();

                // 허용 확장자 (필요시 팀 정책대로 조정)
                Set<String> allowExt = new HashSet<>(Arrays.asList(
                        "txt","pdf","png","jpg","jpeg","gif","zip","hwp","doc","docx","ppt","pptx","xls","xlsx"
                ));

                while (files.hasMoreElements()) {
                    String inputName = String.valueOf(files.nextElement());
                    String storedName = multi.getFilesystemName(inputName);
                    String oriName = multi.getOriginalFileName(inputName);
                    File f = multi.getFile(inputName);

                    if (storedName == null || oriName == null || f == null) continue;

                    // 확장자 체크
                    String ext = "";
                    int dot = oriName.lastIndexOf('.');
                    if (dot >= 0 && dot < oriName.length()-1) ext = oriName.substring(dot+1).toLowerCase();

                    if (!allowExt.contains(ext)) {
                        // 허용되지 않으면 업로드된 파일 삭제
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
                            // 게시글 insert
                            String sql =
                                    "INSERT INTO board (title, content, writer, writer_name, reg_date, hit, is_notice, is_secret, is_updated) " +
                                    "VALUES (?, ?, ?, ?, NOW(), 0, ?, ?, 0)";

                            int boardIdx = -1;

                            try (PreparedStatement ps = conn.prepareStatement(sql, Statement.RETURN_GENERATED_KEYS)) {
                                ps.setString(1, title);
                                ps.setString(2, content);
                                ps.setString(3, writer);
                                ps.setString(4, writerName);
                                ps.setInt(5, isNotice);
                                ps.setInt(6, isSecret);

                                int rows = ps.executeUpdate();
                                if (rows != 1) throw new SQLException("board insert failed");

                                try (ResultSet keys = ps.getGeneratedKeys()) {
                                    if (keys.next()) boardIdx = keys.getInt(1);
                                }
                            }

                            if (boardIdx <= 0) throw new SQLException("invalid boardIdx");

                            // 파일 insert
                            if (!acceptedFiles.isEmpty()) {
                                String fileSql =
                                        "INSERT INTO board_files (board_idx, file_name, file_ori_name, file_size) VALUES (?, ?, ?, ?)";

                                try (PreparedStatement filePstmt = conn.prepareStatement(fileSql)) {
                                    for (Map<String, Object> fm : acceptedFiles) {
                                        filePstmt.setInt(1, boardIdx);
                                        filePstmt.setString(2, String.valueOf(fm.get("stored")));
                                        filePstmt.setString(3, String.valueOf(fm.get("ori")));
                                        filePstmt.setLong(4, ((Long) fm.get("size")).longValue());
                                        filePstmt.executeUpdate();
                                    }
                                }
                            }

                            conn.commit();

                            // 성공 redirect
                            response.sendRedirect("boardList.jsp");
                            successRedirect = true;

                        } catch (Exception e) {
                            conn.rollback();
                            throw e;
                        } finally {
                            conn.setAutoCommit(true);
                        }
                    }
                }

                if (msg != null) {
                    // 실패: 업로드 파일 정리
                    for (File f : newlyCreatedFiles) {
                        try { if (f != null && f.exists()) f.delete(); } catch(Exception ignore) {}
                    }
                }
            }

        } catch (Exception e) {
            getServletContext().log("[boardWriteAction.jsp] error", e);
            for (File f : newlyCreatedFiles) {
                try { if (f != null && f.exists()) f.delete(); } catch(Exception ignore) {}
            }
            msg = "처리 중 오류가 발생했습니다.";
            goHistoryBack = true;
        }
    }

    // redirect 했으면 JSP 출력 금지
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

