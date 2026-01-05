<%@ page language="java" contentType="text/html; charset=UTF-8" pageEncoding="UTF-8"%>
<%@ page import="java.sql.*, java.util.*" %>
<%@ page import="javax.naming.*" %>
<%@ page import="javax.sql.*" %>
<%@ taglib prefix="c" uri="http://java.sun.com/jsp/jstl/core" %>

<%
    request.setCharacterEncoding("UTF-8");

    String cp = request.getContextPath();
    String idx = request.getParameter("idx");

    // 로그인 세션
    Map<String, String> currentUser = (Map<String, String>) session.getAttribute("sks_current_user");

    // ====== JNDI DataSource ======
    DataSource ds = null;
    try {
        ds = (DataSource) new InitialContext().lookup("java:comp/env/jdbc/HospitalDB");
    } catch (Exception e) {
        e.printStackTrace(); // 서버 로그
    }

    // idx 기본 검증
    if (idx == null || idx.trim().isEmpty()) {
        out.println("<script>alert('잘못된 접근입니다.'); location.href='boardList.jsp';</script>");
        return;
    }

    Map<String, Object> post = new HashMap<>();
    List<Map<String, String>> commentList = new ArrayList<>();
    List<Map<String, String>> fileList = new ArrayList<>();

    // 권한 체크용
    String currentUserId = "";
    String currentUserRole = "";
    if (currentUser != null) {
        currentUserId = (currentUser.get("userId") != null) ? currentUser.get("userId")
                        : (currentUser.get("id") != null ? currentUser.get("id") : "");
        currentUserRole = (currentUser.get("role") != null) ? currentUser.get("role") : "";
    }

    if (ds == null) {
        out.println("<script>alert('서버 설정 오류가 발생했습니다.'); location.href='boardList.jsp';</script>");
        return;
    }

    try (Connection conn = ds.getConnection()) {

        // 1) 게시글 조회
        String boardSql = "SELECT * FROM board WHERE idx = ?";
        try (PreparedStatement pstmtB = conn.prepareStatement(boardSql)) {
            pstmtB.setString(1, idx);

            try (ResultSet rsB = pstmtB.executeQuery()) {
                if (rsB.next()) {
                    post.put("id", rsB.getInt("idx"));
                    post.put("title", rsB.getString("title"));
                    post.put("content", rsB.getString("content"));
                    post.put("writer", rsB.getString("writer"));
                    post.put("writer_name", rsB.getString("writer_name"));
                    post.put("reg_date", rsB.getTimestamp("reg_date"));
                    post.put("hit", rsB.getInt("hit"));
                    post.put("notice", rsB.getInt("is_notice") == 1);
                    post.put("secret", rsB.getInt("is_secret") == 1);
                    post.put("is_updated", rsB.getInt("is_updated"));
                    post.put("update_date", rsB.getTimestamp("update_date"));
                } else {
                    out.println("<script>alert('존재하지 않는 게시글입니다.'); location.href='boardList.jsp';</script>");
                    return;
                }
            }
        }

        // 2) 비밀글 접근 통제
        boolean isSecret = Boolean.TRUE.equals(post.get("secret"));
        if (isSecret) {
            String writerId = (post.get("writer") != null) ? String.valueOf(post.get("writer")) : "";
            boolean isAdmin = "ADMIN".equals(currentUserRole);

            if (currentUserId == null || currentUserId.trim().isEmpty() || (!currentUserId.equals(writerId) && !isAdmin)) {
                out.println("<script>alert('비밀글은 작성자 본인과 관리자만 열람할 수 있습니다.'); history.back();</script>");
                return;
            }
        }

        // 3) 조회수 증가
        String updateHitSql = "UPDATE board SET hit = hit + 1 WHERE idx = ?";
        try (PreparedStatement pstmtHit = conn.prepareStatement(updateHitSql)) {
            pstmtHit.setString(1, idx);
            pstmtHit.executeUpdate();
        }

        // 4) 첨부파일 조회
        // ✅ 다운로드는 fileIdx 기반으로 전환하기 위해 idx 포함해서 가져옴
        String fileSql = "SELECT idx, file_name, file_ori_name FROM board_files WHERE board_idx = ? ORDER BY idx ASC";
        try (PreparedStatement pstmtF = conn.prepareStatement(fileSql)) {
            pstmtF.setString(1, idx);

            try (ResultSet rsF = pstmtF.executeQuery()) {
                while (rsF.next()) {
                    Map<String, String> fMap = new HashMap<>();
                    fMap.put("fileIdx", rsF.getString("idx"));              // ✅ 추가
                    fMap.put("fileName", rsF.getString("file_name"));
                    fMap.put("oriName", rsF.getString("file_ori_name"));
                    fileList.add(fMap);
                }
            }
        }

        // 5) 댓글 조회
        String commentSql = "SELECT * FROM board_comments WHERE board_idx = ? ORDER BY reg_date ASC";
        try (PreparedStatement pstmtC = conn.prepareStatement(commentSql)) {
            pstmtC.setString(1, idx);

            try (ResultSet rsC = pstmtC.executeQuery()) {
                while (rsC.next()) {
                    Map<String, String> cMap = new HashMap<>();
                    cMap.put("idx", rsC.getString("idx"));
                    cMap.put("writer", rsC.getString("writer"));
                    cMap.put("writer_name", rsC.getString("writer_name"));
                    cMap.put("content", rsC.getString("content"));
                    cMap.put("reg_date", rsC.getString("reg_date"));
                    cMap.put("is_updated", rsC.getString("is_updated"));
                    cMap.put("update_date", rsC.getString("update_date"));
                    commentList.add(cMap);
                }
            }
        }

    } catch (Exception e) {
        e.printStackTrace();
        out.println("<script>alert('서버 오류가 발생했습니다.'); location.href='boardList.jsp';</script>");
        return;
    }

    request.setAttribute("post", post);
    request.setAttribute("commentList", commentList);
    request.setAttribute("fileList", fileList);

    // 소유자 여부
    String writerIdForOwner = (post.get("writer") != null) ? String.valueOf(post.get("writer")) : "";
    boolean isOwner = (currentUserId != null && currentUserId.equals(writerIdForOwner));
%>

<!DOCTYPE html>
<html>
<head>
    <meta charset="UTF-8">
    <title>SKS 병원 - <c:out value="${post.title}" /></title>
    <script src="https://cdn.tailwindcss.com"></script>
    <script src="https://unpkg.com/lucide@latest"></script>
    <script>
        function showEditForm(idx) {
            document.getElementById('comment-view-' + idx).classList.add('hidden');
            document.getElementById('comment-edit-' + idx).classList.remove('hidden');
        }
        function hideEditForm(idx) {
            document.getElementById('comment-view-' + idx).classList.remove('hidden');
            document.getElementById('comment-edit-' + idx).classList.add('hidden');
        }
    </script>
    <style>
        @import url('https://cdn.jsdelivr.net/gh/orioncactus/pretendard/dist/web/static/pretendard.css');
        :root { --navy-dark:#202429; --blue-point:#2e6ee1; --bg-light:#f1f4f9; --white:#ffffff; --text-gray:#6b7280; }
        * { box-sizing:border-box; -webkit-font-smoothing:antialiased; }
        body { margin:0; padding:0; font-family:'Pretendard', sans-serif; background-color:var(--bg-light); color:var(--navy-dark); }
        header { background:#fff; padding:18px 0; border-bottom:1px solid #e5e7eb; }
        .logo-link { display:flex; align-items:center; text-decoration:none; color:var(--navy-dark); }
        .logo-box { width:38px; height:38px; background:var(--blue-point); border-radius:8px; display:flex; align-items:center; justify-content:center; color:white; font-weight:bold; margin-right:12px; font-size:22px; }
        .logo-text { font-size:26px; font-weight:800; letter-spacing:-1px; }
    </style>
</head>

<body class="bg-gray-50 min-h-screen pb-20">
<header class="mb-8">
    <div class="mx-auto max-w-4xl px-4 flex justify-between items-center">
        <a href="<%= cp %>/index.jsp" class="logo-link">
            <div class="logo-box">S</div>
            <div class="logo-text">SKS 병원</div>
        </a>
    </div>
</header>

<div class="max-w-4xl mx-auto px-4">
    <article class="bg-white rounded-3xl shadow-sm border border-gray-100 overflow-hidden mb-8">
        <div class="p-8 border-b border-gray-50 bg-gray-50/30">
            <div class="flex items-center gap-2 mb-4">
                <c:if test="${post.notice}">
                    <span class="bg-red-100 text-red-600 px-3 py-1 rounded-full text-xs font-bold">공지사항</span>
                </c:if>
                <c:if test="${post.secret}">
                    <span class="bg-gray-100 text-gray-500 px-3 py-1 rounded-full text-xs font-bold flex items-center gap-1">
                        <i data-lucide="lock" class="w-3 h-3"></i> 비밀글
                    </span>
                </c:if>
            </div>

            <h1 class="text-3xl font-extrabold text-gray-900 mb-6">
                <c:out value="${post.title}" />
            </h1>

            <div class="flex justify-between items-center text-sm text-gray-500">
                <span>
                    <c:out value="${post.writer_name}" />(<c:out value="${post.writer}" />) | <c:out value="${post.reg_date}" />
                    <c:if test="${post.is_updated == 1}">
                        <span class="text-xs text-blue-400 ml-2">(수정됨: <c:out value="${post.update_date}" />)</span>
                    </c:if>
                </span>
                <span class="flex items-center gap-1">
                    <i data-lucide="eye" class="w-4 h-4"></i> 조회 <c:out value="${post.hit}" />
                </span>
            </div>
        </div>

        <div class="p-8 text-gray-800 leading-relaxed min-h-[200px] whitespace-pre-wrap">
            <c:out value="${post.content}" />
        </div>

        <c:if test="${not empty fileList}">
            <div class="mx-8 mb-8 p-4 bg-gray-50 rounded-2xl border border-gray-100">
                <div class="flex items-center gap-2 mb-3 text-sm font-bold text-gray-600">
                    <i data-lucide="paperclip" class="w-4 h-4"></i> 첨부파일
                </div>
                <div class="flex flex-wrap gap-2">
                    <c:forEach var="file" items="${fileList}">
                        <%-- ✅ download.jsp는 fileIdx 기반으로 호출하도록 변경 --%>
                        <c:url var="dlUrl" value="download.jsp">
                            <c:param name="fileIdx" value="${file.fileIdx}" />
                        </c:url>

                        <a href="${dlUrl}"
                           class="flex items-center gap-2 bg-white border border-gray-200 px-4 py-2 rounded-xl text-sm text-gray-700 hover:border-blue-400 hover:text-blue-600 transition shadow-sm group">
                            <i data-lucide="download" class="w-3.5 h-3.5 text-gray-400 group-hover:text-blue-500"></i>
                            <c:out value="${file.oriName}" />
                        </a>
                    </c:forEach>
                </div>
            </div>
        </c:if>
    </article>

    <div class="flex justify-between items-center mb-12">
        <a href="boardList.jsp" class="bg-white border px-6 py-2.5 rounded-xl font-bold hover:bg-gray-50 transition shadow-sm flex items-center gap-2">
            <i data-lucide="list" class="w-4 h-4"></i> 목록으로
        </a>

        <% if (isOwner || "ADMIN".equals(currentUserRole)) { %>
            <div class="flex gap-2">
                <a href="boardEdit.jsp?idx=${post.id}" class="bg-white border border-blue-200 text-blue-600 px-6 py-2.5 rounded-xl font-bold hover:bg-blue-50 transition">수정</a>
                <button onclick="if(confirm('정말 삭제하시겠습니까?')) location.href='boardDeleteAction.jsp?idx=${post.id}'"
                        class="bg-red-50 text-red-600 px-6 py-2.5 rounded-xl font-bold hover:bg-red-100 transition">삭제</button>
            </div>
        <% } %>
    </div>

    <section class="mt-12 bg-white rounded-3xl p-8 border border-gray-100 shadow-sm">
        <div class="flex items-center gap-2 mb-8 text-xl font-bold text-gray-900">
            <i data-lucide="message-circle" class="w-6 h-6 text-blue-600"></i>
            댓글 <span class="text-blue-600"><c:out value="${commentList.size()}" /></span>
        </div>

        <div class="space-y-4 mb-10">
            <c:forEach var="comment" items="${commentList}">
                <div class="p-5 rounded-2xl bg-gray-50 border border-gray-100 transition hover:border-blue-200">
                    <div class="flex justify-between items-start mb-2">
                        <div class="flex items-center gap-2">
                            <span class="font-bold text-gray-900 text-sm">
                                <c:out value="${comment.writer_name}" />(<c:out value="${comment.writer}" />)
                            </span>

                            <%
                                Map<String, String> cMap = (Map<String, String>)pageContext.getAttribute("comment");
                                String cWriter = (cMap != null && cMap.get("writer") != null) ? cMap.get("writer") : "";
                                if (cWriter.equals(currentUserId) || "ADMIN".equals(currentUserRole)) {
                            %>
                            <div class="flex gap-2 ml-2">
                                <% if (cWriter.equals(currentUserId)) { %>
                                    <button onclick="showEditForm('<%= cMap.get("idx") %>')"
                                            class="text-xs text-blue-500 hover:text-blue-700 font-bold border border-blue-100 px-2 py-0.5 rounded bg-white shadow-sm">수정</button>
                                <% } %>
                                <button onclick="if(confirm('댓글을 삭제하시겠습니까?')) location.href='commentDeleteAction.jsp?idx=<%= cMap.get("idx") %>&boardIdx=${post.id}'"
                                        class="text-xs text-red-400 hover:text-red-600 font-bold border border-red-100 px-2 py-0.5 rounded bg-white shadow-sm">삭제</button>
                            </div>
                            <% } %>
                        </div>

                        <div class="flex flex-col items-end">
                            <c:choose>
                                <c:when test="${comment.is_updated == '1'}">
                                    <span class="text-[10px] text-blue-500 font-bold flex items-center gap-0.5">
                                        <i data-lucide="rotate-ccw" class="w-3 h-3"></i> 수정됨
                                    </span>
                                    <span class="text-xs text-gray-400"><c:out value="${comment.update_date}" /></span>
                                </c:when>
                                <c:otherwise>
                                    <span class="text-xs text-gray-400"><c:out value="${comment.reg_date}" /></span>
                                </c:otherwise>
                            </c:choose>
                        </div>
                    </div>

                    <div id="comment-view-${comment.idx}" class="text-gray-700 text-sm leading-relaxed whitespace-pre-wrap">
                        <c:out value="${comment.content}" />
                    </div>

                    <div id="comment-edit-${comment.idx}" class="hidden mt-2">
                        <form action="commentEditAction.jsp" method="POST">
                            <input type="hidden" name="idx" value="${comment.idx}">
                            <input type="hidden" name="boardIdx" value="${post.id}">
                            <textarea name="content" required
                                      class="w-full p-3 rounded-xl border-2 border-blue-100 text-sm focus:border-blue-500 outline-none resize-none"><c:out value="${comment.content}" /></textarea>
                            <div class="flex justify-end gap-2 mt-2">
                                <button type="button" onclick="hideEditForm('${comment.idx}')" class="text-xs font-bold text-gray-400">취소</button>
                                <button type="submit" class="text-xs font-bold text-blue-600 border border-blue-600 px-3 py-1 rounded">수정완료</button>
                            </div>
                        </form>
                    </div>
                </div>
            </c:forEach>

            <c:if test="${empty commentList}">
                <div class="text-center py-10 text-gray-400 text-sm italic">등록된 댓글이 없습니다.</div>
            </c:if>
        </div>

        <c:choose>
            <c:when test="${post.notice}">
                <div class="bg-gray-50 rounded-2xl p-6 text-center border border-dashed text-gray-500 text-sm">공지사항에는 댓글을 남길 수 없습니다.</div>
            </c:when>
            <c:when test="${not empty sks_current_user}">
                <form action="commentWriteAction.jsp" method="POST" class="mt-8">
                    <input type="hidden" name="boardIdx" value="${post.id}">
                    <textarea name="content" required placeholder="댓글을 입력해 주세요."
                              class="w-full h-28 p-4 rounded-2xl bg-white border-2 border-gray-100 focus:border-blue-500 outline-none text-sm resize-none transition-all"></textarea>
                    <div class="flex justify-end mt-2">
                        <button type="submit" class="bg-blue-600 text-white px-6 py-2.5 rounded-xl font-bold hover:bg-blue-700 shadow-lg text-sm">댓글 등록</button>
                    </div>
                </form>
            </c:when>
            <c:otherwise>
                <div class="bg-gray-50 rounded-2xl p-6 text-center border border-gray-100 text-gray-500 text-sm">
                    댓글을 작성하시려면 <a href="../login/login.jsp" class="text-blue-600 font-bold underline">로그인</a>이 필요합니다.
                </div>
            </c:otherwise>
        </c:choose>
    </section>
</div>

<script>
    lucide.createIcons();

    // 뒤로가기 시 목록으로
    history.pushState(null, null, location.href);
    window.onpopstate = function() {
        location.href = 'boardList.jsp';
    };
</script>
</body>
</html>

