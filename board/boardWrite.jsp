<%@ page language="java" contentType="text/html; charset=UTF-8" pageEncoding="UTF-8"%>
<%@ page import="java.util.*" %>

<%
    request.setCharacterEncoding("UTF-8");
    String cp = request.getContextPath();

    Map<String, String> currentUser = (Map<String, String>) session.getAttribute("sks_current_user");
    if (currentUser == null) {
        out.println("<script>alert('로그인 후 이용 가능합니다.'); location.href='../login/login.jsp';</script>");
        return;
    }
%>

<!DOCTYPE html>
<html>
<head>
    <meta charset="UTF-8">
    <title>게시글 작성</title>
    <script src="https://cdn.tailwindcss.com"></script>
</head>
<body class="bg-gray-50 min-h-screen">
<div class="max-w-3xl mx-auto p-6">
    <h1 class="text-2xl font-extrabold mb-6">게시글 작성</h1>

    <form action="boardWriteAction.jsp" method="POST" enctype="multipart/form-data"
          class="bg-white p-6 rounded-2xl shadow-sm border border-gray-100">
        <div class="mb-4">
            <label class="block text-sm font-bold mb-2">제목</label>
            <input type="text" name="title" required class="w-full border rounded-xl px-4 py-3">
        </div>

        <div class="mb-4">
            <label class="block text-sm font-bold mb-2">내용</label>
            <textarea name="content" rows="10" required class="w-full border rounded-xl px-4 py-3"></textarea>
        </div>

        <div class="mb-4 flex gap-4">
            <label class="flex items-center gap-2">
                <input type="checkbox" name="is_notice" value="1">
                <span class="text-sm font-bold">공지</span>
            </label>
            <label class="flex items-center gap-2">
                <input type="checkbox" name="is_secret" value="1">
                <span class="text-sm font-bold">비밀글</span>
            </label>
        </div>

        <div class="mb-6">
            <label class="block text-sm font-bold mb-2">첨부파일</label>
            <input type="file" name="files" multiple class="w-full">
            <div class="text-xs text-gray-500 mt-2">허용 확장자/용량 정책은 서버에서 검증됩니다.</div>
        </div>

        <div class="flex justify-end gap-2">
            <a href="boardList.jsp" class="px-5 py-2 rounded-xl border bg-white font-bold hover:bg-gray-50">취소</a>
            <button type="submit" class="px-5 py-2 rounded-xl bg-blue-600 text-white font-bold hover:bg-blue-700">
                등록
            </button>
        </div>
    </form>
</div>
</body>
</html>

