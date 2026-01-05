<%@ page language="java" contentType="text/html; charset=UTF-8" pageEncoding="UTF-8"%>
<%@ page import="java.sql.*" %>
<%@ page import="java.util.*" %>
<%@ page import="javax.naming.*" %>
<%@ page import="javax.sql.*" %>
<%@ taglib prefix="c" uri="http://java.sun.com/jsp/jstl/core" %>
<%@ taglib prefix="fn" uri="http://java.sun.com/jsp/jstl/functions" %>

<%
    request.setCharacterEncoding("UTF-8");
    String cp = request.getContextPath();

    String idx = request.getParameter("idx");
    if (idx == null || idx.trim().isEmpty()) {
        out.println("<script>alert('잘못된 접근입니다.'); location.href='boardList.jsp';</script>");
        return;
    }

    Map<String, String> currentUser = (Map<String, String>) session.getAttribute("sks_current_user");
    String currentUserId = "";
    String currentUserRole = "";
    if (currentUser != null) {
        currentUserId = (currentUser.get("userId") != null) ? currentUser.get("userId")
                        : (currentUser.get("id") != null ? currentUser.get("id") : "");
        currentUserRole = (currentUser.get("role") != null) ? currentUser.get("role") : "";
    }

    DataSource ds = null;
    try {
        ds = (DataSource) new InitialContext().lookup("java:comp/env/jdbc/HospitalDB");
    } catch (Exception e) { e.printStackTrace(); }

    if (ds == null) {
        out.println("<script>alert('서버 설정 오류가 발생했습니다.'); location.href='boardList.jsp';</script>");
        return;
    }

    Map<String, Object> post = new HashMap<>();
    List<Map<String, String>> fileList = new ArrayList<>();

    try (Connection conn = ds.getConnection()) {

        // 게시글
        String sql = "SELECT * FROM board WHERE idx = ?";
        try (PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setString(1, idx);
            try (ResultSet rs = ps.executeQuery()) {
                if (!rs.next()) {
                    out.println("<script>alert('존재하지 않는 게시글입니다.'); location.href='boardList.jsp';</script>");
                    return;
                }
                post.put("id", rs.getInt("idx"));
                post.put("title", rs.getString("title"));
                post.put("content", rs.getString("content"));
                post.put("writer", rs.getString("writer"));
                post.put("writer_name", rs.getString("writer_name"));
                post.put("is_notice", rs.getInt("is_notice"));
                post.put("is_secret", rs.getInt("is_secret"));
            }
        }

        // 권한(작성자/관리자)
        String writerId = (post.get("writer") != null) ? String.valueOf(post.get("writer")) : "";
        boolean isAdmin = "ADMIN".equals(currentUserRole);
        if (currentUserId == null || currentUserId.trim().isEmpty() || (!currentUserId.equals(writerId) && !isAdmin)) {
            out.println("<script>alert('수정 권한이 없습니다.'); history.back();</script>");
            return;
        }

        // 첨부파일
        String fsql = "SELECT idx, file_name, file_ori_name, file_size FROM board_files WHERE board_idx = ? ORDER BY idx ASC";
        try (PreparedStatement ps = conn.prepareStatement(fsql)) {
            ps.setString(1, idx);
            try (ResultSet rs = ps.executeQuery()) {
                while (rs.next()) {
                    Map<String, String> f = new HashMap<>();
                    f.put("fileIdx", rs.getString("idx"));
                    f.put("stored", rs.getString("file_name"));
                    f.put("oriName", rs.getString("file_ori_name"));
                    f.put("size", String.valueOf(rs.getLong("file_size")));
                    fileList.add(f);
                }
            }
        }

    } catch (Exception e) {
        e.printStackTrace();
        out.println("<script>alert('서버 오류가 발생했습니다.'); location.href='boardList.jsp';</script>");
        return;
    }

    request.setAttribute("post", post);
    request.setAttribute("fileList", fileList);
%>

<!DOCTYPE html>
<html>
<head>
    <meta charset="UTF-8">
    <title>게시글 수정</title>
    <script src="https://cdn.tailwindcss.com"></script>
</head>
<body class="bg-gray-50 min-h-screen">
<div class="max-w-3xl mx-auto p-6">
    <h1 class="text-2xl font-extrabold mb-6">게시글 수정</h1>

    <form action="boardEditAction.jsp" method="POST" enctype="multipart/form-data"
          class="bg-white p-6 rounded-2xl shadow-sm border border-gray-100">
        <input type="hidden" name="idx" value="<c:out value='${post.id}'/>">

        <div class="mb-4">
            <label class="block text-sm font-bold mb-2">제목</label>
            <input type="text" name="title" required
                   value="<c:out value='${post.title}'/>"
                   class="w-full border rounded-xl px-4 py-3">
        </div>

        <div class="mb-4">
            <label class="block text-sm font-bold mb-2">내용</label>
            <textarea name="content" rows="10" required
                      class="w-full border rounded-xl px-4 py-3"><c:out value="${post.content}" /></textarea>
        </div>

        <div class="mb-4 flex gap-4">
            <label class="flex items-center gap-2">
                <input type="checkbox" name="is_notice" value="1" <c:if test="${post.is_notice == 1}">checked</c:if>>
                <span class="text-sm font-bold">공지</span>
            </label>
            <label class="flex items-center gap-2">
                <input type="checkbox" name="is_secret" value="1" <c:if test="${post.is_secret == 1}">checked</c:if>>
                <span class="text-sm font-bold">비밀글</span>
            </label>
        </div>

        <div class="mb-4">
            <label class="block text-sm font-bold mb-2">새 첨부파일 추가</label>
            <input type="file" name="files" multiple class="w-full">
        </div>

        <c:if test="${not empty fileList}">
            <div class="mb-6">
                <div class="text-sm font-bold mb-2">기존 첨부파일</div>
                <div class="space-y-2">
                    <c:forEach var="file" items="${fileList}">
                        <label class="flex items-center gap-3 bg-gray-50 border rounded-xl px-4 py-2">
                            <input type="checkbox" name="deleteFileIdx" value="${file.fileIdx}">
                            <span class="text-sm text-gray-700">
                                <c:out value="${file.oriName}" />
                                <span class="text-xs text-gray-400 ml-2">(${file.size} bytes)</span>
                            </span>
                            <input type="text" class="hidden" value="${fn:escapeXml(file.oriName)}" />
                        </label>
                    </c:forEach>
                </div>
                <div class="text-xs text-gray-500 mt-2">삭제할 파일에 체크 후 수정완료를 누르세요.</div>
            </div>
        </c:if>

        <div class="flex justify-end gap-2">
            <a href="boardView.jsp?idx=<c:out value='${post.id}'/>"
               class="px-5 py-2 rounded-xl border bg-white font-bold hover:bg-gray-50">취소</a>
            <button type="submit" class="px-5 py-2 rounded-xl bg-blue-600 text-white font-bold hover:bg-blue-700">
                수정완료
            </button>
        </div>
    </form>
</div>
</body>
</html>

