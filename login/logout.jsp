<%@ page contentType="text/html;charset=UTF-8" language="java" %>
<%
    // 1. 모든 세션 정보 삭제
    session.invalidate();
%>
<script>
    alert("로그아웃 되었습니다.");
    // 2. 메인 페이지로 이동 (index.jsp)
    location.href = "../index.jsp";
</script>
