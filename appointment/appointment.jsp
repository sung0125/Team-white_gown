<%@ page contentType="text/html;charset=UTF-8" language="java" %>
<%@ page import="java.util.*" %>

<%!
    private static String escHtml(String s) {
        if (s == null) return "";
        StringBuilder sb = new StringBuilder(s.length() + 16);
        for (int i = 0; i < s.length(); i++) {
            char c = s.charAt(i);
            switch (c) {
                case '&': sb.append("&amp;"); break;
                case '<': sb.append("&lt;"); break;
                case '>': sb.append("&gt;"); break;
                case '"': sb.append("&quot;"); break;
                case '\'': sb.append("&#39;"); break;
                default: sb.append(c);
            }
        }
        return sb.toString();
    }
    private static String escAttr(String s) { return escHtml(s); }

    // ✅ JS 문자열 컨텍스트용 이스케이프 (onclick/location.href 등에 안전)
    private static String escJs(String s) {
        if (s == null) return "";
        StringBuilder sb = new StringBuilder(s.length() + 16);
        for (int i = 0; i < s.length(); i++) {
            char c = s.charAt(i);
            switch (c) {
                case '\\': sb.append("\\\\"); break;
                case '\'': sb.append("\\'"); break;
                case '"':  sb.append("\\\""); break;
                case '\r': break;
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
    // ✅ 로그인 체크
    Object userObj = session.getAttribute("sks_current_user");
    String cp = request.getContextPath();

    if (userObj == null) {
%>
        <script>
            alert("진료 예약은 로그인 후 이용 가능합니다.");
            location.href = "<%= escJs(cp) %>/login/login.jsp";
        </script>
<%
        return;
    }
%>

<!DOCTYPE html>
<html lang="ko">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>SKS 병원 - 진료예약</title>

    <style>
        @import url('https://cdn.jsdelivr.net/gh/orioncactus/pretendard/dist/web/static/pretendard.css');

        :root{
            --primary-blue:#2e6ee1;
            --bg:#f1f4f9;
            --text:#1e293b;
            --sub:#64748b;
            --border:#e2e8f0;
        }

        *{ box-sizing:border-box; -webkit-font-smoothing:antialiased; }
        body{
            margin:0;
            font-family:'Pretendard', sans-serif;
            background:var(--bg);
            color:var(--text);
        }

        /* header */
        .header{
            background:#fff;
            padding:12px 5%;
            border-bottom:1px solid var(--border);
            display:flex;
            align-items:center;
            justify-content:space-between;
        }
        .logo-container{ display:flex; align-items:center; gap:10px; text-decoration:none; }
        .logo-symbol{
            width:34px; height:34px;
            background:var(--primary-blue);
            color:#fff;
            border-radius:8px;
            display:flex; align-items:center; justify-content:center;
            font-weight:900; font-size:18px;
        }
        .logo-text{
            font-size:20px;
            font-weight:800;
            color:#202429;
            letter-spacing:-0.5px;
        }
        .header-link{
            text-decoration:none;
            font-size:13px;
            font-weight:800;
            color:var(--sub);
            padding:8px 12px;
            border-radius:10px;
            border:1px solid var(--border);
            background:#fff;
            transition:0.2s;
        }
        .header-link:hover{
            color:#fff;
            background:var(--primary-blue);
            border-color:var(--primary-blue);
        }

        .wrap{
            width:90%;
            max-width:520px;
            margin:28px auto 60px;
        }
        .card{
            background:#fff;
            border:1px solid var(--border);
            border-radius:16px;
            padding:28px;
            box-shadow:0 4px 18px rgba(0,0,0,0.03);
        }
        h1{
            margin:0 0 18px 0;
            font-size:19px;
            font-weight:850;
            text-align:center;
        }

        .field{ margin-bottom:14px; }
        label{
            display:block;
            font-size:13px;
            font-weight:800;
            margin-bottom:7px;
            color:var(--sub);
        }
        .input, select, textarea{
            width:100%;
            padding:10px 12px;
            border:1px solid var(--border);
            border-radius:10px;
            font-size:14px;
            outline:none;
            transition:0.2s;
            background:#fff;
            font-family:'Pretendard', sans-serif;
        }
        .input:focus, select:focus, textarea:focus{
            border-color:var(--primary-blue);
            box-shadow:0 0 0 3px rgba(46,110,225,0.10);
        }
        textarea{ resize:vertical; min-height:110px; }

        .btn-row{
            display:flex;
            gap:12px;
            justify-content:flex-end;
            margin-top:10px;
        }
        .btn{
            display:inline-flex;
            align-items:center;
            justify-content:center;
            padding:12px 14px;
            border-radius:12px;
            font-size:14px;
            font-weight:800;
            border:1px solid var(--border);
            cursor:pointer;
            transition:0.2s;
            background:#fff;
            color:var(--sub);
            min-width:110px;
        }
        .btn:hover{ filter:brightness(0.98); }
        .btn-primary{
            background:var(--primary-blue);
            border-color:var(--primary-blue);
            color:#fff;
        }

        @media (max-width:480px){
            .card{ padding:22px; }
            .btn-row{ flex-direction:column; }
            .btn{ width:100%; min-width:unset; }
        }
    </style>
</head>

<body>

<header class="header">
    <a href="<%= escAttr(cp) %>/index.jsp" class="logo-container">
        <div class="logo-symbol">S</div>
        <div class="logo-text">SKS 병원</div>
    </a>
    <a href="<%= escAttr(cp) %>/mypage/mypage.jsp" class="header-link">마이페이지</a>
</header>

<div class="wrap">
    <div class="card">
        <h1>진료 예약</h1>

        <form action="appointment_back.jsp" method="post">
            <div class="field">
                <label>이름</label>
                <input type="text" name="name" class="input" placeholder="실명을 입력하세요" required>
            </div>

            <div class="field">
                <label>전화번호</label>
                <input type="tel" name="phone" class="input" placeholder="010-0000-0000"
                       required pattern="[0-9]{3}-[0-9]{3,4}-[0-9]{4}">
            </div>

            <div class="field">
                <label>진료과</label>
                <select name="department" required>
                    <option value="">진료과를 선택하세요</option>
                    <option value="내과">내과</option>
                    <option value="외과">외과</option>
                    <option value="정형외과">정형외과</option>
                    <option value="신경외과">신경외과</option>
                    <option value="소아과">소아과</option>
                    <option value="산부인과">산부인과</option>
                    <option value="안과">안과</option>
                    <option value="이비인후과">이비인후과</option>
                    <option value="피부과">피부과</option>
                </select>
            </div>

            <div class="field">
                <label>예약 날짜</label>
                <input type="date" name="date" class="input" required>
            </div>

            <div class="field">
                <label>예약 시간</label>
                <select name="time" required>
                    <option value="">시간 선택</option>
                    <option value="09:00:00">09:00</option>
                    <option value="10:00:00">10:00</option>
                    <option value="11:00:00">11:00</option>
                    <option value="14:00:00">14:00</option>
                    <option value="15:00:00">15:00</option>
                    <option value="16:00:00">16:00</option>
                </select>
            </div>

            <div class="field">
                <label>증상 (선택사항)</label>
                <textarea name="symptom" placeholder="증상을 간단히 입력해주세요"></textarea>
            </div>

            <div class="btn-row">
                <button type="button" class="btn"
                        onclick="location.href='<%= escJs(cp) %>/index.jsp'">취소</button>
                <button type="submit" class="btn btn-primary">예약 완료</button>
            </div>
        </form>
    </div>
</div>

</body>
</html>

