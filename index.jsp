<%@ page contentType="text/html;charset=UTF-8" language="java" %>
<%@ taglib prefix="c" uri="http://java.sun.com/jsp/jstl/core" %>
<%@ taglib prefix="fn" uri="http://java.sun.com/jsp/jstl/functions" %>
<%@ page import="java.util.*" %>
<%@ page import="java.sql.*" %>
<%@ page import="javax.naming.*" %>
<%@ page import="javax.sql.*" %>

<%!
    // ===== JS string escape (for onclick/alert/location) =====
    private static String escJs(String s) {
        if (s == null) return "";
        StringBuilder sb = new StringBuilder(s.length() + 16);
        for (int i = 0; i < s.length(); i++) {
            char c = s.charAt(i);
            switch (c) {
                case '\\': sb.append("\\\\"); break;
                case '\'': sb.append("\\'"); break;
                case '"':  sb.append("\\\""); break;
                case '\r': sb.append("\\r"); break;
                case '\n': sb.append("\\n"); break;
                case '\t': sb.append("\\t"); break;
                case '\b': sb.append("\\b"); break;
                case '\f': sb.append("\\f"); break;
                case '<':  sb.append("\\x3C"); break;
                case '>':  sb.append("\\x3E"); break;
                case '&':  sb.append("\\x26"); break;
                default:   sb.append(c);
            }
        }
        return sb.toString();
    }
%>

<%
    // [기능 유지] 세션 및 데이터 로직
    Map<String, String> currentUser = (Map<String, String>) session.getAttribute("sks_current_user");
    String cp = request.getContextPath();

    // [🔄 DB 연동] 실제 공지사항 데이터 가져오기
    List<Map<String, String>> notices = new ArrayList<>();

    // ✅ JNDI DataSource
    DataSource ds = null;
    try {
        ds = (DataSource) new InitialContext().lookup("java:comp/env/jdbc/HospitalDB");
    } catch (Exception e) {
        // ✅ 화면 노출 X, 서버 로그만
        getServletContext().log("[index.jsp] JNDI lookup error", e);
    }

    if (ds != null) {
        String sql = "SELECT idx, title, reg_date FROM board WHERE is_notice = 1 ORDER BY reg_date DESC LIMIT 5";

        try (Connection conn = ds.getConnection();
             PreparedStatement pstmt = conn.prepareStatement(sql);
             ResultSet rs = pstmt.executeQuery()) {

            while (rs.next()) {
                Map<String, String> notice = new HashMap<>();
                notice.put("idx", rs.getString("idx"));
                notice.put("title", rs.getString("title"));

                // 날짜 형식 깔끔하게 변환 (YYYY.MM.DD)
                String fullDate = rs.getString("reg_date");
                notice.put("date", fullDate != null && fullDate.length() >= 10
                        ? fullDate.substring(0, 10).replace("-", ".")
                        : "");

                // DB 공지사항은 모두 '중요' 배지 부여
                notice.put("importance", "중요");
                notices.add(notice);
            }

        } catch (Exception e) {
            getServletContext().log("[index.jsp] notice query error", e);
        }
    }

    // [기능 유지] 퀵 액션 데이터
    List<Map<String, Object>> quickActions = new ArrayList<>();
    Map<String, Object> q1 = new HashMap<>();
    q1.put("title","진료예약"); q1.put("desc","온라인으로 간편하게 진료 예약을 하실 수 있습니다");
    q1.put("link", cp + "/appointment/appointment.jsp"); q1.put("icon", "📅");
    q1.put("mainColor", "#2e6ee1"); q1.put("bgColor", "#eef4ff");
    quickActions.add(q1);

    Map<String, Object> q2 = new HashMap<>();
    q2.put("title","진료예약조회"); q2.put("desc","예약 내역을 확인하고 취소할 수 있습니다");
    q2.put("link", cp + "/appointment-lookup/appointment-lookup.jsp"); q2.put("icon", "🔍");
    q2.put("mainColor", "#10b981"); q2.put("bgColor", "#ecfdf5");
    quickActions.add(q2);

    Map<String, Object> q3 = new HashMap<>();
    q3.put("title","검사결과조회"); q3.put("desc","온라인으로 검사 결과를 편리하게 확인하세요");
    q3.put("link", cp + "/test-results/test-results.jsp"); q3.put("icon", "📋");
    q3.put("mainColor", "#f59e0b"); q3.put("bgColor", "#fffbeb");
    quickActions.add(q3);

    request.setAttribute("notices", notices);
    request.setAttribute("quickActions", quickActions);
    request.setAttribute("currentUser", currentUser);
%>

<!DOCTYPE html>
<html lang="ko">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>SKS 병원 - 건강한 삶을 위한 동반자</title>
    <script>
        function checkLogin(targetUrl) {
            var isLoggedIn = <%= (currentUser != null) %>;
            if (!isLoggedIn) {
                alert("로그인이 필요한 서비스입니다. 로그인 페이지로 이동합니다.");
                location.href = "<%= escJs(cp) %>/login/login.jsp";
                return false;
            }
            location.href = targetUrl;
            return true;
        }
    </script>
    <style>
        @import url('https://cdn.jsdelivr.net/gh/orioncactus/pretendard/dist/web/static/pretendard.css');

        :root {
            --navy-dark: #202429;
            --blue-point: #2e6ee1;
            --bg-light: #f1f4f9;
            --white: #ffffff;
            --text-gray: #6b7280;
        }

        * { box-sizing: border-box; -webkit-font-smoothing: antialiased; }
        body {
            margin: 0; padding: 0;
            font-family: 'Pretendard', sans-serif;
            background-color: var(--bg-light);
            color: var(--navy-dark);
        }
        .container { width: 90%; max-width: 1100px; margin: 0 auto; }

        header { background: #fff; padding: 18px 0; border-bottom: 1px solid #e5e7eb; }
        .header-content { display: flex; justify-content: space-between; align-items: center; }
        .logo-link { display: flex; align-items: center; text-decoration: none; color: var(--navy-dark); transition: 0.2s; }
        .logo-box { width: 38px; height: 38px; background: var(--blue-point); border-radius: 8px; display: flex; align-items: center; justify-content: center; color: white; font-weight: bold; margin-right: 12px; font-size: 22px; }
        .logo-text { font-size: 26px; font-weight: 800; letter-spacing: -1px; }

        nav { background: #fff; border-bottom: 1px solid #e5e7eb; position: sticky; top: 0; z-index: 1000; }
        .nav-content { display: flex; justify-content: space-between; align-items: center; }
        .nav-menu { display: flex; list-style: none; margin: 0; padding: 0; }
        .nav-menu a { display: block; padding: 22px 24px; text-decoration: none; color: var(--navy-dark); font-weight: 700; font-size: 17px; transition: 0.2s; cursor: pointer; }
        .nav-menu a:hover { color: var(--blue-point); }

        .nav-auth { display: flex; gap: 12px; align-items: center; }
        .btn-auth { text-decoration: none; font-size: 15px; font-weight: 700; padding: 10px 24px; border-radius: 8px; transition: 0.3s; }
        .btn-login { background-color: var(--blue-point); color: var(--white) !important; border: 1px solid var(--blue-point); }
        .btn-signup { background-color: var(--white); color: var(--navy-dark) !important; border: 1px solid #d1d5db; }
        .btn-logout { background-color: #f3f4f6; color: #4b5563 !important; border: 1px solid #d1d5db; }

        .hero {
            height: 480px;
            background: #d1d8e0 url('doctor.png') no-repeat center center;
            background-size: cover;
            display: flex; align-items: center;
            position: relative;
            border-bottom: 1px solid #e5e7eb;
        }
        .hero-content { position: relative; z-index: 5; }
        .hero h2 { font-size: 48px; margin: 0 0 15px 0; font-weight: 850; letter-spacing: -2px; line-height: 1.2; }

        .action-container { margin-top: -60px; padding-bottom: 60px; position: relative; z-index: 10; }
        .action-grid { display: grid; grid-template-columns: repeat(3, 1fr); gap: 24px; }
        .action-card { background: var(--white); padding: 45px 30px; border-radius: 20px; border: 1px solid #e5e7eb; transition: 0.3s; cursor: pointer; text-align: center; box-shadow: 0 10px 30px rgba(0,0,0,0.04); }
        .action-card:hover { transform: translateY(-10px); border-color: var(--blue-point); }
        .icon-circle { width: 60px; height: 60px; border-radius: 16px; display: flex; align-items: center; justify-content: center; font-size: 26px; margin: 0 auto 20px auto; }

        .notice-section { padding: 40px 0 80px 0; }
        .notice-list { background: #fff; border-radius: 16px; border: 1px solid #e5e7eb; overflow: hidden; }
        .notice-item { padding: 20px 30px; border-bottom: 1px solid #f3f4f6; display: flex; align-items: center; gap: 20px; transition: 0.2s; cursor: pointer; text-decoration: none; color: inherit; }
        .notice-item:hover { background-color: #f9fafb; }
        .badge { padding: 4px 10px; background: #ef4444; color: white; border-radius: 6px; font-size: 12px; font-weight: 800; }

        footer { background: #1a1d21; color: #9ca3af; padding: 60px 0; font-size: 15px; }
    </style>
</head>
<body>

<header>
    <div class="container header-content">
        <a href="<%= cp %>/index.jsp" class="logo-link">
            <div class="logo-box">S</div>
            <div class="logo-text">SKS 병원</div>
        </a>
        <div class="top-info" style="font-weight: 700; font-size: 14px; color: var(--text-gray);">
            <c:choose>
                <c:when test="${not empty currentUser}">
                    👤 <span style="color:var(--blue-point)"><c:out value="${currentUser.name}" /></span>님 환영합니다
                </c:when>
                <c:otherwise>📞 대표문의 1588-0000</c:otherwise>
            </c:choose>
        </div>
    </div>
</header>

<nav>
    <div class="container nav-content">
        <div class="nav-menu">
            <a onclick="checkLogin('<%= escJs(cp + "/appointment/appointment.jsp") %>')">진료예약</a>
            <a onclick="checkLogin('<%= escJs(cp + "/appointment-lookup/appointment-lookup.jsp") %>')">예약조회</a>
            <a href="<%= cp %>/board/boardList.jsp">커뮤니티</a>
            <a onclick="checkLogin('<%= escJs(cp + "/mypage/mypage.jsp") %>')" style="color: var(--blue-point);">마이페이지</a>
        </div>
        <div class="nav-auth">
            <c:choose>
                <c:when test="${empty currentUser}">
                    <a href="<%= cp %>/login/login.jsp" class="btn-auth btn-login">로그인</a>
                    <a href="<%= cp %>/signup/signup.jsp" class="btn-auth btn-signup">회원가입</a>
                </c:when>
                <c:otherwise>
                    <a href="<%= cp %>/login/logout.jsp" class="btn-auth btn-logout">로그아웃</a>
                </c:otherwise>
            </c:choose>
        </div>
    </div>
</nav>

<main>
    <section class="hero">
        <div class="container">
            <div class="hero-content">
                <h2>환자 중심의 마음으로<br><span style="color:var(--blue-point)">진심을 다하는 진료</span></h2>
                <p style="font-size: 20px; color: var(--text-gray); font-weight: 500;">최첨단 의료 시설과 전문 의료진이 함께합니다.</p>
            </div>
        </div>
    </section>

    <div class="container action-container">
        <div class="action-grid">
            <c:forEach var="action" items="${quickActions}">
                <%-- ✅ onclick에 EL 바로 넣지 말고, 서버에서 JS escape 된 값을 사용 --%>
                <%
                    Map<String, Object> act = (Map<String, Object>) pageContext.getAttribute("action");
                    String safeLink = (act != null && act.get("link") != null) ? escJs(String.valueOf(act.get("link"))) : "";
                %>
                <div onclick="checkLogin('<%= safeLink %>')" class="action-card" style="border-top: 5px solid ${action.mainColor}">
                    <div class="icon-circle" style="background: ${action.bgColor}; color: ${action.mainColor};">${action.icon}</div>
                    <h3 style="margin:0 0 12px 0; font-size:22px; font-weight: 800;">${action.title}</h3>
                    <p style="margin:0; font-size:15px; color:var(--text-gray); font-weight: 500;">${action.desc}</p>
                </div>
            </c:forEach>
        </div>
    </div>

    <section class="notice-section">
        <div class="container">
            <h3 style="font-size: 22px; margin-bottom: 24px; font-weight: 800;">공지사항</h3>
            <div class="notice-list">
                <c:forEach var="notice" items="${notices}">
                    <c:url var="noticeUrl" value="/board/boardView.jsp">
                        <c:param name="idx" value="${notice.idx}" />
                    </c:url>

                    <a href="${noticeUrl}" class="notice-item">
                        <c:if test="${not empty notice.importance}">
                            <span class="badge"><c:out value="${notice.importance}" /></span>
                        </c:if>
                        <span style="color:var(--text-gray); font-size:14px; min-width: 90px; font-weight: 600;">
                            <c:out value="${notice.date}" />
                        </span>
                        <span style="font-weight:600; font-size: 16px;">
                            <c:out value="${notice.title}" />
                        </span>
                    </a>
                </c:forEach>

                <c:if test="${empty notices}">
                    <div class="notice-item" style="justify-content: center; color: var(--text-gray);">등록된 공지사항이 없습니다.</div>
                </c:if>
            </div>
        </div>
    </section>
</main>

<footer>
    <div class="container">
        <h4 style="color: white; margin-bottom: 10px;">SKS 병원</h4>
        <p>서울특별시 강남구 테헤란로 123 | 1588-0000</p>
        <div style="margin-top:30px; font-size:13px; border-top:1px solid #2d3135; padding-top:20px;">© 2025 SKS Hospital. All rights reserved.</div>
    </div>
</footer>

</body>
</html>

