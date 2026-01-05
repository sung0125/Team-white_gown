<%@ page contentType="text/html; charset=UTF-8" pageEncoding="UTF-8" %>
<%@ page import="java.sql.*" %>
<%@ page import="java.io.*" %>
<%@ page import="javax.naming.*" %>
<%@ page import="javax.sql.*" %>

<%
    request.setCharacterEncoding("UTF-8");

    String fileIdx = request.getParameter("fileIdx");
    if (fileIdx == null || fileIdx.trim().isEmpty()) {
        out.println("<script>alert('잘못된 접근입니다.'); history.back();</script>");
        return;
    }

    DataSource ds = null;
    try {
        ds = (DataSource) new InitialContext().lookup("java:comp/env/jdbc/HospitalDB");
    } catch (Exception e) {
        e.printStackTrace();
    }

    if (ds == null) {
        out.println("<script>alert('서버 설정 오류가 발생했습니다.'); history.back();</script>");
        return;
    }

    String stored = null;
    String ori = null;

    try (Connection conn = ds.getConnection()) {
        String sql = "SELECT file_name, file_ori_name FROM board_files WHERE idx = ?";
        try (PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setString(1, fileIdx);
            try (ResultSet rs = ps.executeQuery()) {
                if (rs.next()) {
                    stored = rs.getString(1);
                    ori = rs.getString(2);
                }
            }
        }
    } catch (Exception e) {
        e.printStackTrace();
        out.println("<script>alert('서버 오류가 발생했습니다.'); history.back();</script>");
        return;
    }

    if (stored == null || stored.trim().isEmpty()) {
        out.println("<script>alert('파일을 찾을 수 없습니다.'); history.back();</script>");
        return;
    }

    String uploadDir = "/var/lib/tomcat9/uploads_data";
    File f = new File(uploadDir, stored);
    if (!f.exists() || !f.isFile()) {
        out.println("<script>alert('파일이 존재하지 않습니다.'); history.back();</script>");
        return;
    }

    // 다운로드 헤더
    response.reset();
    response.setContentType("application/octet-stream");

    String downloadName = (ori != null && !ori.isEmpty()) ? ori : stored;
    String encoded = java.net.URLEncoder.encode(downloadName, "UTF-8").replaceAll("\\+", "%20");
    response.setHeader("Content-Disposition", "attachment; filename*=UTF-8''" + encoded);
    response.setHeader("Content-Length", String.valueOf(f.length()));

    try (BufferedInputStream in = new BufferedInputStream(new FileInputStream(f));
         BufferedOutputStream outStream = new BufferedOutputStream(response.getOutputStream())) {
        byte[] buf = new byte[8192];
        int len;
        while ((len = in.read(buf)) != -1) {
            outStream.write(buf, 0, len);
        }
        outStream.flush();
    }
%>

